package simple_allocator

import "core:log"

/*
 Allocator state.
 The allocator only operates within the pool and this structure, so it should be completely possible
 to use multiple allocators at once for different pools.

 Allocator uses the same pool both for allocating blocks and for entries (descriptors) describing the blocks.
 Because we can't tell the number of entries like we can't tell the number of bytes we will need,
 both are dynamic: blocks are allocated from the top of the pool and descriptor entries from the bottom.
 
 The pool_cork value marks the dynamic bottom of the area used for blocks;
 the size of the descriptor entry area is simply entry_count*size_of(Allocator_Entry).
 
 When these two values touch, the pool is full and cannot be used for further allocations.
 
 For simpler accounting, we also keep an independent count of free bytes in the pool.
 */
Allocator :: struct {
	/*
	 A dynamic array of entries describing both the allocated blocks
	 and blocks that were freed but not returned to the pool.

	 The entries are (should be) always sorted by the address of the appropriate block,
	 in ascending order (this holds because we never rearrange the entries nor the blocks,
	 and only remove entries from the end when blocks are returned to the pool).
	 */
	entries:     uintptr,
	entry_count: u64,       // number of entries
	pool_bottom: uintptr,   // lowest address in the pool
	pool_top:    uintptr,   // highest address in the pool
	pool_cork:   uintptr,   // the bottom of the pool area already used for blocks

	/*
	 Number of free bytes in total, i.e. free space in the pool (below cork and above
	 the end of descriptor array) plus all freed blocks. Takes into account the space
	 allocated by descriptor entries.
	 */
	free:        u64,
}

/*
 Information about an allocated or freed block that was separated
 from the main pool.
 */
Allocator_Entry :: struct {
	/*
	 Address of the block.
	 */
	block_address: uintptr,

	/*
	 Size of the block in bytes; positive if the block is allocated,
	 negative if it is free.
	 */
	block_size:    i64,
}

init_allocator :: proc (allocator: ^Allocator, pool: uintptr, pool_size: u64) {
	allocator.pool_bottom = pool
	allocator.pool_top = pool + uintptr(pool_size)
	allocator.free = pool_size

	// descriptor entries are added to the beginning (aka bottom) of the pool
	allocator.entries = allocator.pool_bottom
	allocator.entry_count = 0

	// blocks are added from the end (top) of the pool
	allocator.pool_cork = allocator.pool_top
}

/*
 Returns the amount of memory consumed by bookkeeping records.
 */
get_bookkeeping_size :: proc (allocator: ^Allocator) -> u64 {
	return allocator.entry_count * size_of(Allocator_Entry)
}

/*
 Returns a pointer to the descriptor entry with given index in the block descriptor pool.
 Entries are numbered starting from 0 monotonically and never shuffled, but their array can shrink in size
 if blocks are returned to the pool.
 */
_get_entry :: proc (allocator: ^Allocator, index: u64) -> ^Allocator_Entry {
	assert(index < allocator.entry_count)
	entry := (^Allocator_Entry)(uintptr(allocator.entries) + uintptr(index*size_of(Allocator_Entry)))
	return entry
}

alloc :: proc (allocator: ^Allocator, request: u64) -> uintptr {

//	log.info("alloc() called with", request)

	// a surprisingly frequent special case
	if request == 0 {
		return 0
	}

	// exit early if hopeless
	// if allocator.free < request {
	// 	log.error("not enough memory: need", request, ", have", allocator.free)
	// 	return 0
	// }

	// first, try to find an unused block of the same or similar larger size
	// (prefer blocks of the same size)
	result := _allocate_with_existing_entries(allocator, request)
	if result != 0 {
		log.info("allocated", request, "B by reusing block", rawptr(result))
		return result
	}

	adjusted_request := (request%16 == 0) ? request : 1 + 16*(request/16)
	assert(adjusted_request >= request)
//	log.info("no matching entry, allocating from pool, adjusted request", adjusted_request, "free", allocator.free)

	// check if there is enough room in the pool for the new block and its description entry
	// if allocator.free < size_of(Allocator_Entry) + adjusted_request {
	// 	log.error("out of memory in the pool, would need", adjusted_request)
	// 	return 0
	// }

	result = _allocate_from_pool(allocator, request)
	if result != 0 {
		log.info("allocated", request, "B from the pool,", allocator.free, "free")
	}
	return result
}

_allocate_with_existing_entry :: proc (allocator: ^Allocator, entry: ^Allocator_Entry) -> uintptr {
	assert(entry.block_size < 0)
	entry.block_size = -entry.block_size
	allocator.free -= u64(entry.block_size)
	return entry.block_address
}

_allocate_with_existing_entries :: proc (allocator: ^Allocator, request: u64) -> uintptr {
	assert(request > 0)

	// in attempt to limit fragmentation,
	// we can accept blocks with similar but higher capacity
	acceptable_min_size := request
	acceptable_max_size := max(16, 3*request/2)

	// peruse the entries to find a sufficiently large free block
	// (start from the end because newest entries have the largest chance to be freed)
	candidate_block_entry: ^Allocator_Entry = nil
	for i in 0..<allocator.entry_count {
		entry := _get_entry(allocator, i)
		if entry.block_size < 0 &&
			-entry.block_size >= i64(acceptable_min_size) &&
			-entry.block_size <= i64(acceptable_max_size) {

			// if the block is exactly the requested size, it is an immediate match
			if -entry.block_size == i64(request) {
				return _allocate_with_existing_entry(allocator, entry)
			}

			// if the size does not match exactly but is reasonable, remember it
			candidate_block_entry := entry
		}
	}

	// we have not found an exact match, what about a sufficient-enough one?
	if candidate_block_entry != nil {
		return _allocate_with_existing_entry(allocator, candidate_block_entry)
	}

	// no suitable entry was found
	return 0
}

_allocate_from_pool :: proc (allocator: ^Allocator, request: u64) -> uintptr {
	assert(request > 0)

	// we will need memory both for the new block and for its descriptor entry
	total_size_needed := request + size_of(Allocator_Entry)

	// fail early if the free space simply is not enough
	if allocator.free < total_size_needed {
		return 0
	}

	// sanity check:
	// if we hit the bottom of the pool by trying to add an allocator entry,
	// we have made a mistake in calculating free space somewhere
	assert(uintptr(allocator.entries) + uintptr(get_bookkeeping_size(allocator)) < allocator.pool_cork)

	// take the requested amount of space from the pool
	address := allocator.pool_cork - uintptr(request)
	allocator.pool_cork -= uintptr(request)

	// create a new entry for the newly allocated block
	entry := (^Allocator_Entry)(uintptr(allocator.entries) + uintptr(size_of(Allocator_Entry)*allocator.entry_count))
	allocator.entry_count += 1
	entry.block_address = address
	entry.block_size = i64(request)

	// reduce the free space by the size of the new block,
	// and also by the entry describing the new block
	allocator.free -= request
	allocator.free -= size_of(Allocator_Entry)

	return address
}

/*
 Frees a previously allocated block.
 Returns true normally, false if an error occurred.
 On error, no change is done to the allocations, and the error is logged.
 */
free :: proc (allocator: ^Allocator, address: uintptr) -> bool {

	if address < allocator.pool_bottom || address > allocator.pool_top {
		log.error("address not from this pool:", rawptr(address))
		return false
	}

	// peruse the entries to find where this address belongs
	// (start from the end because most churn happens at the end)
	candidate_block_entry: ^Allocator_Entry = nil
	for i := allocator.entry_count-1; i32(i)>=0; i = i-1 {
		entry := _get_entry(allocator, i)

		if address == entry.block_address {
			if entry.block_size < 0 {
				log.error("double free: addr", rawptr(address), "size", entry.block_size)
				return false
			}

			// update free size by block size, but remember that the descriptor entry stays
			allocator.free += u64(entry.block_size)

			// mark the block as free
			entry.block_size = -entry.block_size

			log.info("freed block", rawptr(address), "size", -entry.block_size, allocator.free, "B free")

			// if this was the last allocated block, return it into pool and try if more could be returned
			if i == allocator.entry_count - 1 {
				for _try_coalesce_last_block(allocator) { /* pass */ }
			}

			// paranoia: catch errors in free size calculations as soon as possible
			// assert(allocator.free == u64(allocator.entry_count*size_of(Allocator_Entry)) +
			// 	u64(allocator.pool_top - allocator.pool_bottom))

			return true
		}
	}

	log.error("address is not a block start:", rawptr(address))
	return false
}

/*
 Attempts to return the last freed block to the pool.
 This is only possible if there is no non-free block at the end.
 Returns true on success, false on failure.
 On success, it is useful to call this again to catch all possible coalescences.
 */
_try_coalesce_last_block :: proc (allocator: ^Allocator) -> bool {

	// beware for this special case
	if allocator.entry_count == 0 {
		return false
	}

	entry := _get_entry(allocator, allocator.entry_count - 1)
	if entry.block_size < 0 {

		// last entry should always match the block that is the last,
		// so it should start right at the cork; if not, there is something seriously wrong
		assert(entry.block_address == allocator.pool_cork)
		log.info("freed block", rawptr(entry.block_address), "size", -entry.block_size, "B, returned to pool")

		// move the cork to reflect the freed block;
		// the free counter stays unchanged because the block is already freed
		allocator.pool_cork += uintptr(-entry.block_size)

		// clear the entry and invalidate it by reducing the array length
		entry.block_size = 0
		entry.block_address = 0
		allocator.entry_count -= 1

		// we have freed the entry so add that to the free memory
		allocator.free += size_of(Allocator_Entry)
		return true
	}
	return false
}

log_allocator_stats :: proc (allocator: ^Allocator) {
	log.info("allocator:", allocator.free, "B free,", allocator.pool_top - allocator.pool_cork, "B alloc'd,",
		allocator.entry_count*size_of(Allocator_Entry), "B overhead")
}

main :: proc() {
	// pass, this is a library
}
