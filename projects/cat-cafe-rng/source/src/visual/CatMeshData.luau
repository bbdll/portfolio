--!strict
-- OTOMATİK ÜRETİLDİ: tools/catmesh/build_obj.py. Elle düzenleme; CatShapes.luau'yu değiştirip yeniden üret.
-- center: mesh sınır kutusu merkezi (parçanın eklem noktasına göre), size: sınır kutusu boyutu.
-- importRotationY: içe aktarıcının mesh'e uyguladığı Y dönüşü (derece); iskelet bunu geri alır.

export type MeshInfo = { id: string, center: Vector3, size: Vector3, tris: number }

local CatMeshData = {}

CatMeshData.importRotationY = 180
CatMeshData.headScale = 0.8
CatMeshData.earBase = Vector3.new(0.5120, 0.4800, 0.0160)
CatMeshData.earTilt = 24
CatMeshData.ears = {
	big = { length = 0.66, radius = 0.34 },
	normal = { length = 0.5, radius = 0.3 },
	small = { length = 0.38, radius = 0.28 },
	tuft = { length = 0.5, radius = 0.3 },
}

CatMeshData.meshes = {
	cat_ear_big = { id = "rbxassetid://77491159641297", center = Vector3.new(-0.0012, 0.2109, -0.0002), size = Vector3.new(0.6759, 1.0981, 0.5430), tris = 620 },
	cat_ear_big_hull = { id = "rbxassetid://100109927220718", center = Vector3.new(0.0006, 0.2082, -0.0001), size = Vector3.new(0.7260, 1.1384, 0.5736), tris = 340 },
	cat_ear_big_inner = { id = "rbxassetid://75184318252022", center = Vector3.new(0.0000, 0.3438, -0.1412), size = Vector3.new(0.3653, 0.4476, 0.2423), tris = 184 },
	cat_ear_normal = { id = "rbxassetid://137693957047739", center = Vector3.new(0.0001, 0.1506, -0.0000), size = Vector3.new(0.5979, 0.8988, 0.4792), tris = 520 },
	cat_ear_normal_hull = { id = "rbxassetid://131593320780310", center = Vector3.new(0.0018, 0.1509, -0.0003), size = Vector3.new(0.6448, 0.9460, 0.5115), tris = 286 },
	cat_ear_normal_inner = { id = "rbxassetid://101791497881707", center = Vector3.new(0.0016, 0.2750, -0.1226), size = Vector3.new(0.3060, 0.3100, 0.2052), tris = 132 },
	cat_ear_small = { id = "rbxassetid://86601803541322", center = Vector3.new(-0.0000, 0.1097, -0.0007), size = Vector3.new(0.5584, 0.7777, 0.4451), tris = 440 },
	cat_ear_small_hull = { id = "rbxassetid://82634483295995", center = Vector3.new(0.0004, 0.1092, 0.0002), size = Vector3.new(0.6080, 0.8234, 0.4866), tris = 242 },
	cat_ear_small_inner = { id = "rbxassetid://75708005160343", center = Vector3.new(0.0005, 0.2234, -0.1153), size = Vector3.new(0.2798, 0.2068, 0.1906), tris = 94 },
	cat_ear_tuft = { id = "rbxassetid://121813736224386", center = Vector3.new(-0.0002, 0.1944, -0.0007), size = Vector3.new(0.5972, 0.9863, 0.4781), tris = 720 },
	cat_ear_tuft_hull = { id = "rbxassetid://95573959604196", center = Vector3.new(-0.0006, 0.1915, 0.0012), size = Vector3.new(0.6476, 1.0318, 0.5161), tris = 396 },
	cat_ear_tuft_inner = { id = "rbxassetid://126561659384326", center = Vector3.new(0.0020, 0.2750, -0.1232), size = Vector3.new(0.3077, 0.3100, 0.2064), tris = 186 },
	cat_head = { id = "rbxassetid://70917968180061", center = Vector3.new(0.0004, -0.0003, -0.0216), size = Vector3.new(2.0125, 1.5667, 1.6408), tris = 2998 },
	cat_head_blaze = { id = "rbxassetid://83667127610933", center = Vector3.new(0.0049, -0.3160, -0.5558), size = Vector3.new(1.4354, 0.7120, 0.5974), tris = 794 },
	cat_head_cap = { id = "rbxassetid://108880928178653", center = Vector3.new(0.0041, 0.5179, -0.1022), size = Vector3.new(1.8451, 0.5558, 1.3309), tris = 1756 },
	cat_head_hull = { id = "rbxassetid://87386485799671", center = Vector3.new(-0.0005, -0.0007, -0.0212), size = Vector3.new(2.0737, 1.6257, 1.7014), tris = 1650 },
	cat_head_mask = { id = "rbxassetid://121934828213953", center = Vector3.new(-0.0009, -0.1846, -0.5674), size = Vector3.new(1.2453, 0.9106, 0.5743), tris = 994 },
	cat_head_muzzle = { id = "rbxassetid://75968523789256", center = Vector3.new(-0.0007, -0.3827, -0.5557), size = Vector3.new(0.7980, 0.5415, 0.5971), tris = 540 },
	cat_head_patch_a = { id = "rbxassetid://102910536491884", center = Vector3.new(-0.4983, 0.2249, -0.0023), size = Vector3.new(1.0237, 1.1163, 1.1431), tris = 1398 },
	cat_head_patch_b = { id = "rbxassetid://91160957872387", center = Vector3.new(0.3963, 0.4509, 0.2959), size = Vector3.new(0.9516, 0.6587, 0.6650), tris = 638 },
	cat_head_tabby = { id = "rbxassetid://103495022901802", center = Vector3.new(-0.0003, 0.2577, -0.0267), size = Vector3.new(2.0303, 1.0754, 1.4761), tris = 2050 },
	cat_leg_front = { id = "rbxassetid://89402706727929", center = Vector3.new(-0.0003, -0.3552, -0.0723), size = Vector3.new(0.5435, 1.2486, 0.6462), tris = 700 },
	cat_leg_front_hull = { id = "rbxassetid://116465466131113", center = Vector3.new(-0.0006, -0.3557, -0.0743), size = Vector3.new(0.5948, 1.2993, 0.7024), tris = 384 },
	cat_leg_front_mitt = { id = "rbxassetid://111435431368184", center = Vector3.new(0.0014, -0.8053, -0.0742), size = Vector3.new(0.5660, 0.3706, 0.6739), tris = 458 },
	cat_leg_front_sock = { id = "rbxassetid://99315117548860", center = Vector3.new(0.0010, -0.6553, -0.0739), size = Vector3.new(0.5668, 0.6706, 0.6733), tris = 644 },
	cat_leg_front_stripes = { id = "rbxassetid://115860463221615", center = Vector3.new(0.0000, -0.2132, -0.0006), size = Vector3.new(0.4640, 0.6736, 0.4639), tris = 408 },
	cat_leg_hind = { id = "rbxassetid://113038836979601", center = Vector3.new(0.0001, -0.3095, 0.0211), size = Vector3.new(0.6258, 1.3324, 0.9177), tris = 900 },
	cat_leg_hind_hull = { id = "rbxassetid://72799829439914", center = Vector3.new(0.0012, -0.3081, 0.0198), size = Vector3.new(0.6683, 1.3870, 0.9635), tris = 494 },
	cat_leg_hind_mitt = { id = "rbxassetid://116301759184387", center = Vector3.new(-0.0019, -0.8039, -0.0737), size = Vector3.new(0.5610, 0.3677, 0.6764), tris = 378 },
	cat_leg_hind_sock = { id = "rbxassetid://126901685232464", center = Vector3.new(0.0003, -0.6539, 0.0030), size = Vector3.new(0.5716, 0.6677, 0.8299), tris = 670 },
	cat_leg_hind_stripes = { id = "rbxassetid://71140424009663", center = Vector3.new(-0.0014, -0.2132, 0.0197), size = Vector3.new(0.6448, 0.6736, 0.9404), tris = 612 },
	cat_tail_seg = { id = "rbxassetid://131139909620923", center = Vector3.new(0.0003, -0.0000, 0.1500), size = Vector3.new(0.3178, 0.3184, 0.6193), tris = 260 },
	cat_tail_seg_hull = { id = "rbxassetid://93904452525265", center = Vector3.new(-0.0001, 0.0013, 0.1494), size = Vector3.new(0.3635, 0.3607, 0.6634), tris = 142 },
	cat_tail_seg_ring = { id = "rbxassetid://124555968890166", center = Vector3.new(-0.0000, -0.0002, 0.1500), size = Vector3.new(0.3425, 0.3428, 0.1500), tris = 158 },
	cat_tail_tip = { id = "rbxassetid://75244182992730", center = Vector3.new(0.0010, -0.0001, 0.1845), size = Vector3.new(0.3859, 0.3880, 0.6687), tris = 320 },
	cat_tail_tip_hull = { id = "rbxassetid://140102466815520", center = Vector3.new(0.0011, 0.0004, 0.1844), size = Vector3.new(0.4340, 0.4341, 0.7153), tris = 176 },
	cat_torso = { id = "rbxassetid://138991043554032", center = Vector3.new(-0.0007, -0.0277, -0.0131), size = Vector3.new(1.6924, 1.6121, 2.3853), tris = 2400 },
	cat_torso_belly = { id = "rbxassetid://103224655606125", center = Vector3.new(-0.0056, -0.6323, 0.0077), size = Vector3.new(1.5000, 0.4247, 2.0908), tris = 1326 },
	cat_torso_bib = { id = "rbxassetid://98410698281433", center = Vector3.new(0.0002, -0.2842, -0.8190), size = Vector3.new(1.6618, 1.0084, 0.7980), tris = 1092 },
	cat_torso_hull = { id = "rbxassetid://90711839454338", center = Vector3.new(0.0000, -0.0273, -0.0137), size = Vector3.new(1.7647, 1.6820, 2.4528), tris = 1320 },
	cat_torso_lower = { id = "rbxassetid://71507443660282", center = Vector3.new(-0.0006, -0.4323, -0.0026), size = Vector3.new(1.7180, 0.8247, 2.3814), tris = 2166 },
	cat_torso_patch_a = { id = "rbxassetid://71740620945678", center = Vector3.new(-0.3701, 0.2553, 0.1156), size = Vector3.new(0.9758, 0.9443, 1.6695), tris = 1050 },
	cat_torso_patch_b = { id = "rbxassetid://108987943832689", center = Vector3.new(0.3901, 0.2554, 0.0086), size = Vector3.new(0.9400, 1.0692, 1.8598), tris = 988 },
	cat_torso_spots = { id = "rbxassetid://82150517471205", center = Vector3.new(-0.0065, 0.5176, -0.0430), size = Vector3.new(1.5572, 0.5430, 1.6051), tris = 632 },
	cat_torso_stripes = { id = "rbxassetid://122622665797964", center = Vector3.new(-0.0005, 0.4055, 0.2033), size = Vector3.new(1.7089, 0.7710, 1.9725), tris = 1602 },
} :: { [string]: MeshInfo }

-- Yüz bağlantı noktaları (kafa yerel koordinatı): { konum, yüzey normali }
CatMeshData.face = {
	blushL = { Vector3.new(-0.5280, -0.1920, -0.6995), Vector3.new(-0.2969, -0.0418, -0.9540) },
	blushR = { Vector3.new(0.5280, -0.1920, -0.6995), Vector3.new(0.2969, -0.0418, -0.9540) },
	eyeL = { Vector3.new(-0.3760, -0.0240, -0.7414), Vector3.new(-0.2695, 0.0453, -0.9619) },
	eyeR = { Vector3.new(0.3760, -0.0240, -0.7414), Vector3.new(0.2695, 0.0453, -0.9619) },
	lidL1 = { Vector3.new(-0.5120, 0.0000, -0.6929), Vector3.new(-0.3760, 0.1408, -0.9158) },
	lidL2 = { Vector3.new(-0.3760, -0.0800, -0.7427), Vector3.new(-0.2399, -0.0028, -0.9708) },
	lidL3 = { Vector3.new(-0.2400, 0.0000, -0.7746), Vector3.new(-0.2103, 0.0000, -0.9776) },
	lidR1 = { Vector3.new(0.2400, 0.0000, -0.7746), Vector3.new(0.2103, 0.0000, -0.9776) },
	lidR2 = { Vector3.new(0.3760, -0.0800, -0.7427), Vector3.new(0.2399, -0.0028, -0.9708) },
	lidR3 = { Vector3.new(0.5120, 0.0000, -0.6929), Vector3.new(0.3760, 0.1408, -0.9158) },
	mouthLowL = { Vector3.new(-0.0720, -0.3600, -0.8199), Vector3.new(-0.1326, -0.3734, -0.9181) },
	mouthLowR = { Vector3.new(0.0720, -0.3600, -0.8199), Vector3.new(0.1326, -0.3734, -0.9181) },
	mouthMid = { Vector3.new(0.0000, -0.3280, -0.8351), Vector3.new(0.0000, -0.2388, -0.9711) },
	mouthTop = { Vector3.new(0.0000, -0.2480, -0.8421), Vector3.new(0.0000, 0.0512, -0.9987) },
	mouthUpL = { Vector3.new(-0.1520, -0.3280, -0.8130), Vector3.new(-0.2775, -0.2510, -0.9274) },
	mouthUpR = { Vector3.new(0.1520, -0.3280, -0.8130), Vector3.new(0.2775, -0.2510, -0.9274) },
	nose = { Vector3.new(0.0000, -0.1840, -0.8337), Vector3.new(0.0000, 0.1948, -0.9808) },
	whiskerL1 = { Vector3.new(-0.3520, -0.2400, -0.7425), Vector3.new(-0.3540, -0.1036, -0.9295) },
	whiskerL2 = { Vector3.new(-0.3520, -0.3040, -0.7307), Vector3.new(-0.3787, -0.2428, -0.8931) },
	whiskerR1 = { Vector3.new(0.3520, -0.2400, -0.7425), Vector3.new(0.3540, -0.1036, -0.9295) },
	whiskerR2 = { Vector3.new(0.3520, -0.3040, -0.7307), Vector3.new(0.3787, -0.2428, -0.8931) },
} :: { [string]: { Vector3 } }

return CatMeshData
