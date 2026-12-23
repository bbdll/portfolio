# V7 model upload
#asset #decision

Roblox approved 55/55 models for Skip and Summon. The batch covers 33 base creatures, 8 night-only creatures and 14 pets.

Source manifest `/workspace/ss-upload/v7/v7_uploaded_assets.json`

The IDs in `assets/uploaded_assets.json` match `CreatureModels.luau` and `Pets.luau`. ModelLibrary loads and validates both sets before publishing each template in ReplicatedStorage. PetController clones pets by key. Missing, rejected or empty models use the tier-colored stud brick.

In Studio, check asset permissions, both creature forms, night spawns, pet scale and follower pivots. Simulate a failed load and a late template to verify fallback and recovery.

- Local commit: 
