class_name SpellCatalog
extends Resource
## 咒语目录：SpellSystem 启动时加载本资源，新增咒语只需在此登记。

@export var spells: Array[SpellDef] = []
@export var ring_order: Array[StringName] = []


func get_spell(id: StringName) -> SpellDef:
	for s in spells:
		if s != null and s.id == id:
			return s
	return null


func get_by_id(id: StringName) -> SpellDef:
	return get_spell(id)
