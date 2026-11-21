"""Closes the windows setup opened, without saving."""
import os, sys; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kk

kk.osa('tell application "TextEdit" to close every document saving no', 'tell application "TextEdit" to quit')
kk.osa('tell application "Calculator" to quit')
kk.osa('tell application "Finder" to close every Finder window')
kk.sleep(4)
print("workspaces:", kk.apps_by_number())
