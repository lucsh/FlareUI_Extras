"""Runs the addon against FlareUI's real unit frame code with FlareUI's own test doubles.
usage: python3 tests/run.py <FlareUI git clone>      (needs the Python package lupa)"""
import os, sys
import lupa.luajit21 as lupa
here = os.path.dirname(os.path.abspath(__file__))
os.chdir(sys.argv[1])
read = lambda name: open(os.path.join(here, name)).read()
for test in ("runic.lua", "gemstone.lua"):
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)   # each on fresh frames
    lua.globals().ADDON_DIR = os.path.dirname(here)
    lua.execute(read("setup.lua") + read(test))
for test in ("autofade.lua", "plategems.lua", "platepull.lua"):       # on other FlareUI test setups
    lua = lupa.LuaRuntime(unpack_returned_tuples=True)
    lua.globals().ADDON_DIR = os.path.dirname(here)
    lua.execute(read(test))
