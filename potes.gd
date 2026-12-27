extends RefCounted
## Potes 3 e 4: espelho dos potes 1 e 2 no outro lado da cintura do Lampião.
## O modelo só traz dois, então malha, osso e balanço são copiados ao carregar.

const QUADRO := 1.0 / 30.0
const FOLGA := 0.12 # m do meio do pote ao eixo da coxa; os potes 1 e 2 ficam a 0,12 ou mais


static func espelha(modelo: Node3D, anim: AnimationPlayer) -> void:
	var osso: Skeleton3D = modelo.find_children("*", "Skeleton3D", true, false)[0]
	for i: int in [1, 2]:
		var original: MeshInstance3D = modelo.find_child("Pote_%d" % i, true, false)
		var de := osso.find_bone("pote_%d" % i)
		var nome := "pote_%d" % (i + 2)
		var quadril := osso.get_bone_parent(de)
		# espelho do lado do corpo, visto do quadril
		var eixo := osso.get_bone_global_rest(quadril).basis.orthonormalized()
		var lado := Transform3D(eixo.inverse() * Basis.from_scale(Vector3(-1, 1, 1)) * eixo)
		var para := osso.add_bone(nome)
		osso.set_bone_parent(para, quadril)
		osso.set_bone_rest(para, lado * osso.get_bone_rest(de) * lado)
		osso.reset_bone_pose(para)

		var pele := Skin.new()
		pele.add_named_bind(nome, osso.get_bone_global_rest(para).affine_inverse())
		var pote := MeshInstance3D.new()
		pote.name = "Pote_%d" % (i + 2)
		pote.mesh = malha(original.mesh)
		pote.skin = pele
		pote.skeleton = original.skeleton
		original.get_parent().add_child(pote)
		var centro := osso.get_bone_global_rest(para).affine_inverse() * pote.mesh.get_aabb().get_center()
		for clipe in anim.get_animation_list():
			balanco(anim.get_animation(clipe), clipe, "pote_%d" % i, nome, lado, osso, centro)


static func malha(de: Mesh) -> ArrayMesh:
	var nova := ArrayMesh.new()
	for s in de.get_surface_count():
		var a := de.surface_get_arrays(s)
		var pontos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var normais: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var tangentes: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]
		var ossos: PackedInt32Array = a[Mesh.ARRAY_BONES]
		for v in pontos.size():
			pontos[v].x *= -1
			normais[v].x *= -1
			tangentes[v * 4] *= -1
			tangentes[v * 4 + 3] *= -1
		ossos.fill(0) # a pele nova só tem um osso
		var faces: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		faces.reverse() # espelhada, a face viraria para dentro
		a[Mesh.ARRAY_VERTEX] = pontos
		a[Mesh.ARRAY_NORMAL] = normais
		a[Mesh.ARRAY_TANGENT] = tangentes
		a[Mesh.ARRAY_BONES] = ossos
		a[Mesh.ARRAY_INDEX] = faces
		nova.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		nova.surface_set_material(s, de.surface_get_material(s))
	return nova


static func balanco(clipe: Animation, nome_clipe: String, de: String, para: String, lado: Transform3D, osso: Skeleton3D, centro: Vector3) -> void:
	var origem := faixa_de(clipe, de, Animation.TYPE_POSITION_3D)
	var giros := faixa_de(clipe, de, Animation.TYPE_ROTATION_3D)
	var perna := faixa_de(clipe, "coxa_L", Animation.TYPE_ROTATION_3D)
	if faixa_de(clipe, para, Animation.TYPE_ROTATION_3D) >= 0:
		return # o clipe fica na memória entre as cenas
	var base := str(clipe.track_get_path(giros).get_concatenated_names()) + ":"
	var faixa_pos := clipe.add_track(Animation.TYPE_POSITION_3D)
	clipe.track_set_path(faixa_pos, NodePath(base + para))
	var faixa_giro := clipe.add_track(Animation.TYPE_ROTATION_3D)
	clipe.track_set_path(faixa_giro, NodePath(base + para))
	var coxa := osso.get_bone_rest(osso.find_bone("coxa_L")).origin
	var canela := osso.get_bone_rest(osso.find_bone("canela_L")).origin
	# andando e correndo, a perna esquerda repete a direita meio ciclo depois
	var ciclo := nome_clipe in ["caminhada", "corrida"]
	var n := ceili(clipe.length / QUADRO)
	for k in n + 1:
		var t := clipe.length * k / n
		var fonte := fposmod(t + clipe.length / 2, clipe.length) if ciclo else t
		var pos := lado * clipe.position_track_interpolate(origem, fonte)
		var giro := (lado.basis * Basis(clipe.rotation_track_interpolate(giros, fonte)) * lado.basis).orthonormalized()
		var joelho := coxa + clipe.rotation_track_interpolate(perna, t) * canela
		clipe.position_track_insert_key(faixa_pos, t, pos)
		clipe.rotation_track_insert_key(faixa_giro, t, afasta(giro, pos, centro, coxa, joelho).get_rotation_quaternion())


## Gira o pote no gancho até ele sair da frente da coxa.
static func afasta(giro: Basis, gancho: Vector3, centro: Vector3, coxa: Vector3, joelho: Vector3) -> Basis:
	for passo in 60:
		var pote := gancho + giro * centro
		var fora := pote - Geometry3D.get_closest_point_to_segment(pote, coxa, joelho)
		var eixo := (giro * centro).cross(fora)
		if fora.length() >= FOLGA or eixo.length() < 0.0001:
			break
		giro = Basis(eixo.normalized(), 0.03) * giro
	return giro


static func faixa_de(clipe: Animation, osso: String, tipo: int) -> int:
	for i in clipe.get_track_count():
		if clipe.track_get_type(i) == tipo and clipe.track_get_path(i).get_concatenated_subnames() == osso:
			return i
	return -1
