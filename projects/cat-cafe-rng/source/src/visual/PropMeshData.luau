--!strict
-- OTOMATİK ÜRETİLDİ: tools/blender/meshpack.py propids <Model>. Blender sahne eşyaları (tools/blender/cutscene_props.py;
-- Studio Import 3D ile yüklenen MeshId'ler). Boşken cutscene eski parça kaidesini ve kutu resmini kullanır.

export type PropInfo = { id: string, center: Vector3, size: Vector3 }

local PropMeshData = {}

PropMeshData.importRotationY = 180
PropMeshData.meshes = {
	Kaide_Tas = { id = "rbxassetid://96050890074656", center = Vector3.new(0.0000, 0.9500, 0.0000), size = Vector3.new(9.8000, 1.9000, 9.8000) },
	Kaide_Altin = { id = "rbxassetid://97428935439163", center = Vector3.new(0.0000, 1.2107, 0.0000), size = Vector3.new(9.9000, 1.4927, 9.9000) },
	Kaide_Mucevher = { id = "rbxassetid://83060365394617", center = Vector3.new(0.0000, 0.9000, 0.0000), size = Vector3.new(8.3353, 1.4280, 8.3353) },
	Kutu_Govde = { id = "rbxassetid://101105070094182", center = Vector3.new(0.0000, 1.2500, 0.0000), size = Vector3.new(3.0000, 2.5000, 3.0000) },
	Kutu_Kapak = { id = "rbxassetid://129840880490480", center = Vector3.new(0.0000, 3.0278, 0.0000), size = Vector3.new(3.3500, 1.5657, 3.3500) },
	Kutu_Kurdele = { id = "rbxassetid://79926479149101", center = Vector3.new(0.0000, 1.2500, 0.0000), size = Vector3.new(3.0600, 2.5200, 0.5500) },
	Kutu_KapakKurdele = { id = "rbxassetid://84392337928771", center = Vector3.new(0.0000, 2.6200, 0.0000), size = Vector3.new(3.4000, 0.7800, 3.4000) },
	Kutu_Goz = { id = "rbxassetid://87409561320790", center = Vector3.new(0.0000, 1.2500, 1.5200), size = Vector3.new(1.8400, 0.6900, 0.2700) },
	Kutu_Parlak = { id = "rbxassetid://89580681392796", center = Vector3.new(0.0800, 1.3800, 1.6600), size = Vector3.new(1.4400, 0.2000, 0.2000) },
	Kutu_Allik = { id = "rbxassetid://125273971502383", center = Vector3.new(0.0000, 0.9000, 1.5300), size = Vector3.new(2.5800, 0.2880, 0.1200) },
	Kutu_Burun = { id = "rbxassetid://73277800126072", center = Vector3.new(0.0000, 0.9800, 1.5400), size = Vector3.new(0.2400, 0.1920, 0.1200) },
} :: { [string]: PropInfo }

return PropMeshData
