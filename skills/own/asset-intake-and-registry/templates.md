# asset-intake-and-registry templates

## assets.csv columns
```
id,name,class,status,source,tool_or_store,script_or_prompt_hash,human_edits,ai_content,
licence,licence_url,licence_snapshot_path,commercial_ok,engine_restricted,attribution_required,allowed_platforms,platform_targets,
tris_lod0,lod_count,texel_density,texture_set,qa_pass,deform_test,perf_budget_ok,used_in,owner_agent,
intake_stage,source_url,author,download_date,ip_risk,scan_report_path,whitelist_rebuilt,packagelink_removed,reupload_id,upload_id,moderation_status,clean_intermediate_path,attribution_line,restyle_minutes,reject_reason,notes
```

## Enums
- name: project naming convention
- class: hero / prop / kit / env / char / ui / vfx / sfx / music
- status: blockout / wip / qa / approved / in-game / cut
- source: generated / script / store / cc0 / free_marketplace / commission / hybrid
- ai_content: none / partial / full / unknown
- commercial_ok: y / n
- engine_restricted: n, or y + which engine
- attribution_required: n, or the required text
- allowed_platforms / platform_targets: roblox / steam (comma list)
- deform_test: pass / fail / na
- intake_stage (third-party only): candidate / quarantine / scanned / rebuilt / approved / rejected
- ip_risk: clear / suspect / reject
- whitelist_rebuilt: y / n
- packagelink_removed: y / n / na
- moderation_status (Roblox): pending / approved / rejected / na

## candidates list (docs/asset-candidates.csv)
```
url,thumbnail_path,why,platform_target,found_date,needed_by_task,status
```

## Scan report (record only)
```
asset id, file, found: scripts / remotes / obfuscated strings / binaries / editor hooks / autoexec / external URLs, author flag (ok / reject)
```

## Steam AI disclosure export (docs/ai-disclosure.csv)
```
id,name,class,ai_content,pre_generated_or_live,tool_or_store,notes
```

## Credits (CREDITS.md)
```
<asset name> by <author> - <licence> - <source_url>
```
