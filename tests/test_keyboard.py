import ctypes as c
import sys

lib = c.CDLL(sys.argv[1])
ptr, uint = c.c_void_p, c.c_uint


class Names(c.Structure):
    _fields_ = [(name, c.c_char_p) for name in ("rules", "model", "layout", "variant", "options")]


def function(name, result, args):
    fn = getattr(lib, "xkb_" + name)
    fn.restype, fn.argtypes = result, args
    return fn


context = function("context_new", ptr, [uint])(1)
assert function("context_include_path_append", c.c_int, [ptr, c.c_char_p])(context, sys.argv[2].encode())
compile_map = function("keymap_new_from_names", ptr, [ptr, c.POINTER(Names), uint])
state_new = function("state_new", ptr, [ptr])
update = function("state_update_key", uint, [ptr, uint, c.c_int])
symbol = function("state_key_get_one_sym", uint, [ptr, uint])
locked = function("state_mod_name_is_active", c.c_int, [ptr, c.c_char_p, uint])
group = function("state_serialize_layout", uint, [ptr, uint])
set_mask = function("state_update_mask", uint, [ptr, uint, uint, uint, uint, uint, uint])
keycode = function("keymap_key_by_name", uint, [ptr, c.c_char_p])
levels = function("keymap_num_levels_for_key", uint, [ptr, uint, uint])
syms = function("keymap_key_get_syms_by_level", c.c_int,
                [ptr, uint, uint, uint, c.POINTER(c.POINTER(uint))])


def keymap(layout):
    names = Names(b"evdev", b"pc104", layout, b"", b"grp:shifts_toggle")
    result = compile_map(context, c.byref(names), 0)
    assert result, layout
    return result


custom = keymap(b"eu-caps,de-caps")
stock = keymap(b"eu,de")
caps = keycode(custom, b"CAPS")
left, right = keycode(custom, b"LFSH"), keycode(custom, b"RTSH")
a = keycode(custom, b"AC01")
assert function("keymap_num_layouts", uint, [ptr])(custom) == 2

for index in (0, 1):
    state = state_new(custom)
    set_mask(state, 0, 0, 0, 0, 0, index)
    assert symbol(state, caps) == 0xFB  # ucircumflex
    update(state, caps, 1)
    update(state, caps, 0)
    assert locked(state, b"Lock", 4) == 0
    for shift in (left, right):
        update(state, shift, 1)
        assert symbol(state, caps) == 0xFFE5  # Caps_Lock
        update(state, caps, 1)
        update(state, caps, 0)
        update(state, shift, 0)
        assert locked(state, b"Lock", 4) == 1
        assert symbol(state, a) == ord("A")
        assert symbol(state, caps) == 0xFB
        update(state, caps, 1)
        update(state, caps, 0)
        assert locked(state, b"Lock", 4) == 1
        update(state, shift, 1)
        update(state, caps, 1)
        update(state, caps, 0)
        update(state, shift, 0)
        assert locked(state, b"Lock", 4) == 0
        assert symbol(state, a) == ord("a")
    function("state_unref", None, [ptr])(state)

state = state_new(custom)
for expected in (1, 0):
    update(state, left, 1)
    update(state, right, 1)
    update(state, right, 0)
    update(state, left, 0)
    assert group(state, 128) == expected
    assert locked(state, b"Lock", 4) == 0
function("state_unref", None, [ptr])(state)

# Every other key retains all symbols/levels of both original layouts.
minimum = function("keymap_min_keycode", uint, [ptr])(custom)
maximum = function("keymap_max_keycode", uint, [ptr])(custom)
for key in range(minimum, maximum + 1):
    if key == caps:
        continue
    for index in (0, 1):
        count = levels(custom, key, index)
        assert count == levels(stock, key, index), (key, index)
        for level in range(count):
            actual, expected = c.POINTER(uint)(), c.POINTER(uint)()
            n = syms(custom, key, index, level, c.byref(actual))
            m = syms(stock, key, index, level, c.byref(expected))
            assert list(actual[:n]) == list(expected[:m]), (key, index, level)

for km in (custom, stock):
    function("keymap_unref", None, [ptr])(km)
function("context_unref", None, [ptr])(context)
print("Both layouts: Caps/Shift+Caps, Lock state, both-Shift switching and unchanged other key symbols passed.")
