# Mends the JavaScript of a Godot web export. Run it on the exported index.js after every export:
#   python web_glue.py <web folder>/index.js
#
# A threaded web export draws each frame into an offscreen framebuffer, and Emscripten copies it onto the canvas at the
# frame's end. Before the copy it asks gl.getParameter(gl.SCISSOR_TEST). Chrome and Edge answer that by waiting for the GPU
# to run every command of the frame. gl.isEnabled gives the same answer from the browser's own state, with no wait.
#
# It replaces one exact text. If an export's code differs, it fails loudly and changes nothing. A mended file passes.
import sys

MENDS = [
	(
		"var prevScissorTest=gl.getParameter(3089);",
		"var prevScissorTest=gl.isEnabled(3089);",
		"the frame's copy onto the canvas asks the scissor's state without waiting for the GPU",
	),
]


def main() -> int:
	if len(sys.argv) != 2:
		print("usage: web_glue.py <index.js>")
		return 2
	path = sys.argv[1]
	with open(path, encoding="utf-8") as f:
		text = f.read()
	for old, new, why in MENDS:
		n_old = text.count(old)
		if n_old == 1:
			text = text.replace(old, new)
			print("WEB GLUE: " + why)
		elif n_old == 0 and text.count(new) == 1:
			print("WEB GLUE: already mended, " + why)
		else:
			print("WEB GLUE FAILED: the export's glue changed (%d of the old text), mend by hand: %s" % (n_old, why))
			return 1
	with open(path, "w", encoding="utf-8", newline="") as f:
		f.write(text)
	return 0


if __name__ == "__main__":
	sys.exit(main())
