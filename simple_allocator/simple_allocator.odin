package simple_allocator

import "core:log"

Allocator :: struct {
	entries:     uintptr,	// in fact [^]Allocator_Entry
	entry_count: u64,
	pool_bottom: uintptr,
	pool_top:    uintptr,
	pool_cork:   uintptr,   // marks the end of free space in the pool
	free:        u64,
}

/*
 Information about an allocated or freed block that was separated
 from the main pool.
 */
Allocator_Entry :: struct {
	block_address: uintptr,

	/*
	 Size of the block in bytes.
	 */
	block_size:    u64,
	allocated:     bool,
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

alloc :: proc (allocator: ^Allocator, request: u64) -> uintptr {

	log.info("alloc() called with: ", request)

	// a surprisingly frequent special case
	if request == 0 {
		return 0
	}

	// exit early if hopeless
	if allocator.free < request {
		return 0
	}

	// first, try to find an unused block of the same or similar larger size
	// (prefer blocks of the same size)
	acceptable_min_size := request
	acceptable_max_size := max(16, 3*request/2)
	log.info("allocating should be possible, trying", acceptable_min_size, "..", acceptable_max_size)
	for i in 0..<allocator.entry_count {
		entry := (^Allocator_Entry)(uintptr(allocator.entries) + uintptr(i*size_of(Allocator_Entry)))
		if !entry.allocated &&
			entry.block_size >= acceptable_min_size &&
			entry.block_size <= acceptable_max_size {

			// reuse the existing free entry
			entry.allocated = true

			// reduce the free size by the block size
			allocator.free -= entry.block_size

			log.info("allocated from an unused entry")
			return entry.block_address
		}
	}

	adjusted_request := (request%16 == 0) ? request : 1 + 16*(request/16)
	assert(adjusted_request >= request)
	log.info("no matching entry, allocating from pool, adjusted request", adjusted_request, "free", allocator.free)

	// check if there is enough room in the pool for the new block and its description entry
	if allocator.free < size_of(Allocator_Entry) + adjusted_request {
		log.info("no space for new entry, sorry")
		return 0
	}

	return _allocate_from_pool(allocator, request)
}

_allocate_existing_entry :: proc (allocator: ^Allocator, entry: ^Allocator_Entry) -> uintptr {
	assert(entry.allocated == false)
	entry.allocated = true
	allocator.free -= entry.block_size
	return entry.block_address
}

_allocate_from_previous_entries :: proc (allocator: ^Allocator, request: u64) -> uintptr {
	assert(request > 0)

	// in attempt to limit fragmentation,
	// we can accept blocks with similar but higher capacity
	acceptable_min_size := request
	acceptable_max_size := min(16, 2*request)

	// peruse the entries to find a sufficiently large free block
	candidate_block_entry: ^Allocator_Entry = nil
	for i in 0..<allocator.entry_count {
		entry := (^Allocator_Entry)(uintptr(allocator.entries) + uintptr(i*size_of(Allocator_Entry)))
		if !entry.allocated &&
			entry.block_size >= acceptable_min_size &&
			entry.block_size <= acceptable_max_size {

			// if the block is exactly the requested size, it is an immediate match
			if entry.block_size == request {
				return _allocate_existing_entry(allocator, entry)
			}

			// if the size does not match exactly but is reasonable, remember it
			candidate_block_entry := entry
		}
	}

	// we have not found an exact match, what about a sufficient-enough one?
	if candidate_block_entry != nil {
		return _allocate_existing_entry(allocator, candidate_block_entry)
	}

	// no suitable entry was found
	return 0
}

_allocate_from_pool :: proc (allocator: ^Allocator, request: u64) -> uintptr {
	assert(request > 0)

	// we will need memory both for the new block and for its descriptor
	total_size_needed := request + size_of(Allocator_Entry)

	// fail early if the free space simply is not enough
	if allocator.free < total_size_needed {
		log.info("there is not enough space in pool, would need", total_size_needed)
		return 0
	}

	log.info("taking", total_size_needed, "from pool")

	// sanity check:
	// if we hit the bottom of the pool by trying to add an allocator entry,
	// we have made a mistake in calculating free space somewhere
	log.info("bookkeeping has", allocator.entry_count, "entries, bookkeeping size is", get_bookkeeping_size(allocator))
	log.info("entries @", uintptr(allocator.entries), "pool @", allocator.pool_bottom)
	assert(uintptr(allocator.entries) + uintptr(get_bookkeeping_size(allocator)) < allocator.pool_cork)

	// take the requested amount of space off the top of the pool
	address := allocator.pool_cork - uintptr(request)
	allocator.pool_cork -= uintptr(request)

	// create a new entry for the newly allocated block
	entry := (^Allocator_Entry)(uintptr(allocator.entries) + uintptr(size_of(Allocator_Entry)*allocator.entry_count))
	allocator.entry_count += 1
	entry.block_address = address
	entry.block_size = request
	entry.allocated = true

	// reduce the free space by the size of the new block,
	// and also by the entry describing the new block
	allocator.free -= request + size_of(Allocator_Entry)

	return address
}

free :: proc (allocator: ^Allocator, address: uintptr) -> bool {

	if address < allocator.pool_bottom || address > allocator.pool_top {
		log.error("free: invalid argument: address not in pool:", address)
		return false
	}

	// peruse the entries to find where this address belongs
	candidate_block_entry: ^Allocator_Entry = nil
	for i in 0..<allocator.entry_count {
		entry := (^Allocator_Entry)(uintptr(allocator.entries) + uintptr(i*size_of(Allocator_Entry)))

		if address == entry.block_address {

			// this is it; mark the block as free for reuse
			entry.allocated = false
			allocator.free += entry.block_size
			return true
		}
	}

	// this should probably be a panic in release code
	log.error("free: memory corruption: address in pool but owned by no entry!", address)
	return false
}

main :: proc() {
	// pass, this is a library
}

import "core:testing"

TESTING_POOL_SIZE :: 65536
TESTING_POOL: [TESTING_POOL_SIZE]u8 = {}

/*
 Test the initialization and simplest possible allocations of 16 byte blocks.
 */
@(test)
test1 :: proc(t: ^testing.T) {
	allocator: Allocator

    init_allocator(&allocator, uintptr(&TESTING_POOL), TESTING_POOL_SIZE)

    testing.expect(t, allocator.free == TESTING_POOL_SIZE)
    testing.expect(t, allocator.entry_count == 0)

    // three consecutive allocations
    // they should be nicely ordered in the pool one after another

    first_16 := alloc(&allocator, 16)
    testing.expect_value(t, first_16, uintptr(&TESTING_POOL) + TESTING_POOL_SIZE - 16)
    testing.expect_value(t, allocator.free, TESTING_POOL_SIZE - 16 - size_of(Allocator_Entry))

    second_16 := alloc(&allocator, 16)
    testing.expect_value(t, second_16, uintptr(&TESTING_POOL) + TESTING_POOL_SIZE - 32)
    testing.expect_value(t, allocator.free, TESTING_POOL_SIZE - 32 - 2*size_of(Allocator_Entry))

    third_16 := alloc(&allocator, 16)
    testing.expect_value(t, third_16, uintptr(&TESTING_POOL) + TESTING_POOL_SIZE - 48)
    testing.expect_value(t, allocator.free, TESTING_POOL_SIZE - 48 - 3*size_of(Allocator_Entry))

    // try freeing the middle one
    // free memory should increase by 16 but not more because the block is freed
    // but its descriptor entry still stands

    ok := free(&allocator, second_16)
    testing.expect(t, ok)
    testing.expect_value(t, allocator.free, TESTING_POOL_SIZE - 32 - 3*size_of(Allocator_Entry))

    // next allocation of the same size should be satisfied using the same entry
    // so the free space should return to the same value and the block should have the same address

    second_16_again := alloc(&allocator, 16)
    testing.expect_value(t, second_16_again, second_16)
    testing.expect_value(t, allocator.free, TESTING_POOL_SIZE - 48 - 3*size_of(Allocator_Entry))
}
