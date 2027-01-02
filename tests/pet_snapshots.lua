-- Run from the repository root with: lua tests/pet_snapshots.lua
local mobs = {}
windower = {
    register_event = function() end,
    ffxi = {
        get_player = function() end,
        get_mob_by_id = function(id) return mobs[id] end,
        get_mob_by_index = function(index) return mobs[index] end,
    },
}
function ff_register_action_handler() end
function ff_register_outgoing_chunk_handler() end
dofile('Gnosis/libs/log_builders.lua')

local start = os.time()
local a = { id = 101, name = 'Cornelia', hpp = 100 }
local b = { id = 102, name = 'Sylvie', hpp = 100 }
local function probe(owner, change)
    local rows, state = {}, {}
    b.hpp = 100
    for i = 1, 60 do
        if change and i == 31 then b.hpp = 95 end
        ff_log_pet_snapshot(rows, start, state, 'A', a)
        ff_log_pet_snapshot(rows, start, state, owner, b)
    end
    return #rows
end
assert(probe('B', false) == 2, 'different owners')
assert(probe('A', false) == 2, 'two companions of one owner')
assert(probe('A', true) == 3, 'one HP change')

local rows, state = {}, {}
local hp = {100, 90, 80, 70, 60, 50, 40, 30, 20, 10, 0, 50}
for i = 1, 52 do
    for id, hpp in ipairs(hp) do
        ff_log_pet_snapshot(rows, start, state, 'A', {id=id, name='Luopan', hpp=hpp})
    end
end
assert(#rows == #hp, 'unchanged same-name entities replayed')

local enc = {
    start_os = start, pet_log = {}, pet_ids = {}, packet_pet_ids = {},
    last_pet_state = {}, last_party_pet_ids = {},
}
local log = enc.pet_log
mobs[1] = {id=1, name='A', is_npc=false}
mobs[2] = {id=2, name='B', is_npc=false}
mobs[a.id], mobs[b.id] = a, b
local function packet(id, owner)
    local pid = ff_map_pet_owner(enc.pet_ids, {}, nil, id, owner)
    assert(pid == id)
    enc.packet_pet_ids[pid] = true
end
packet(a.id, 1)
packet(b.id, 1)
local function poll(primary, self)
    local party = {}
    if primary then
        enc.pet_ids[primary.id] = 'A'
        party[primary.id] = primary
    end
    ff_poll_pet_snapshots(enc, party, self and 'A', self)
end
local old = {id=201, name='Luopan', hpp=100}
local new = {id=202, name='Luopan', hpp=100}
mobs[old.id], mobs[new.id] = old, new
for i = 1, 60 do poll(old, old) end
assert(#log == 3, 'local, party and packet paths must agree')
packet(old.id, 1)
old.hpp = 0
poll(new)
assert(#log == 4 and log[4].pet == 'Luopan' and log[4].hpp == 100, 'same-HP replacement')
assert(enc.pet_ids[old.id] == 'A' and not enc.packet_pet_ids[old.id], 'retain attribution only')
new.hpp = 90
poll(new)
poll(new)
assert(#log == 5 and log[5].hpp == 90, 'real HP change')
poll(nil)
poll(new)
assert(#log == 6, 'ID reused after a gap')
packet(a.id, 2)
poll(new)
assert(#log == 7 and log[7].owner == 'B', 'changed owner')
mobs[b.id] = nil
poll(new)
assert(not enc.packet_pet_ids[b.id] and #log == 7, 'vanished packet pet')
mobs[b.id] = b
packet(b.id, 1)
poll(new)
assert(#log == 8 and log[8].pet == b.name, 'packet pet reappeared')
print('Pet snapshot tests passed')
