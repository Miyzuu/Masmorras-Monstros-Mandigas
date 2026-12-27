class_name ItemVisuals
extends RefCounted

## Fotos do modelo e de objetos 3D, feitas por assets/art/tools/icones.gd.
static var atlas := suave()
const SOL := Rect2(0, 0, 128, 128)
const LUA := Rect2(128, 0, 128, 128)
const RELOGIO := Rect2(256, 0, 128, 128)
const BALAS := Rect2(128, 128, 128, 128)
const TAPA := Rect2(256, 128, 128, 128)
const RIFLE := Rect2(384, 128, 256, 128)
const PEIXEIRA := Rect2(640, 128, 256, 128)
const REGIOES := {
	"coin": Rect2(384, 0, 128, 128),
	"health_potion": Rect2(512, 0, 128, 128),
	"armor_head": Rect2(640, 0, 128, 128),
	"armor_chest": Rect2(768, 0, 128, 128),
	"armor_legs": Rect2(896, 0, 128, 128),
	"armor_feet": Rect2(0, 128, 128, 128),
}


## O projeto usa filtro de pixel; estes ícones são fotos e precisam encolher com suavidade.
static func suave() -> CanvasTexture:
	var textura := CanvasTexture.new()
	textura.diffuse_texture = preload("res://assets/art/ui/icones_3d.png")
	textura.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	return textura


static func draw_item(target: CanvasItem, rect: Rect2, item_id: String) -> void:
	if not REGIOES.has(item_id):
		target.draw_rect(rect.grow(-rect.size.x * 0.25), Color("6a5542"))
		return
	draw_icon(target, rect, REGIOES[item_id])


static func draw_icon(target: CanvasItem, rect: Rect2, regiao: Rect2, cor := Color.WHITE) -> void:
	var lado := regiao.size * minf(rect.size.x / regiao.size.x, rect.size.y / regiao.size.y)
	target.draw_texture_rect_region(atlas, Rect2(rect.get_center() - lado * 0.5, lado), regiao, cor)
