class_name TilePad
extends RefCounted
## A tile sheet with the one-pixel border that TileSetAtlasSource otherwise makes for itself (use_texture_padding): it reads
## the sheet back from the graphics card, copies it tile by tile and uploads it again, all at the end of one frame.
## Made here from the Image in hand, it is uploaded once. Matches the engine's drawing pixel for pixel.
##
## For sheets of whole tiles with no margins or gaps of their own. Every tile must be one cell of the grid.


## `sheet` with a border round every tile. Safe on a worker thread. No mipmaps: the engine's own copy has none either.
static func of(sheet: Image, tile: Vector2i) -> Image:
	var src: Image = sheet
	if src.is_compressed() or src.has_mipmaps() or src.get_format() != Image.FORMAT_RGBA8:
		src = sheet.duplicate()
		if src.is_compressed():
			src.decompress()
		src.clear_mipmaps()
		src.convert(Image.FORMAT_RGBA8)
	var count: Vector2i = src.get_size() / tile
	var step: Vector2i = tile + Vector2i(2, 2)
	var far: Vector2i = tile - Vector2i.ONE
	var out: Image = Image.create(count.x * step.x, count.y * step.y, false, Image.FORMAT_RGBA8)
	for y: int in count.y:
		for x: int in count.x:
			var a: Vector2i = Vector2i(x, y) * tile
			var b: Vector2i = Vector2i(x, y) * step + Vector2i.ONE
			out.blit_rect(src, Rect2i(a, tile), b)
			# each side again, one pixel out
			out.blit_rect(src, Rect2i(a, Vector2i(tile.x, 1)), b + Vector2i(0, -1))
			out.blit_rect(src, Rect2i(a + Vector2i(0, far.y), Vector2i(tile.x, 1)), b + Vector2i(0, tile.y))
			out.blit_rect(src, Rect2i(a, Vector2i(1, tile.y)), b + Vector2i(-1, 0))
			out.blit_rect(src, Rect2i(a + Vector2i(far.x, 0), Vector2i(1, tile.y)), b + Vector2i(tile.x, 0))
			# and the corners
			out.set_pixelv(b - Vector2i.ONE, src.get_pixelv(a))
			out.set_pixelv(b + Vector2i(tile.x, -1), src.get_pixelv(a + Vector2i(far.x, 0)))
			out.set_pixelv(b + Vector2i(-1, tile.y), src.get_pixelv(a + Vector2i(0, far.y)))
			out.set_pixelv(b + tile, src.get_pixelv(a + far))
	return out


## Gives `source` a bordered sheet and tells it so. Call it before create_tile; the tiles keep their coordinates.
static func dress(source: TileSetAtlasSource, bordered: Texture2D, tile: Vector2i) -> void:
	source.use_texture_padding = false
	source.margins = Vector2i.ONE
	source.separation = Vector2i(2, 2)
	source.texture = bordered
	source.texture_region_size = tile
