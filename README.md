# RAW Photo Cleanup

Move RAW originals without a matching final JPEG into a recoverable quarantine. The script scans files directly inside the two selected folders; it does not scan subfolders or alter JPEGs. Windows PowerShell 5.1 is included with Windows.

## Use

Keep `raw-cleanup.bat` and `raw-cleanup.ps1` together. Double-click `raw-cleanup.bat`, then enter or drag in the final JPEG folder and original RAW folder. Review every `[CANDIDATE]` path in the preview. Type **MOVE** to move those files into a sibling `.raw-cleanup-quarantine` folder, or press Enter to cancel. No files are permanently deleted. The batch launcher uses `RemoteSigned` for its PowerShell process only; it does not change the machine's saved execution policy.

Matching is by exact base filename, ignoring case. `DSC_0123.jpg` keeps `DSC_0123.NEF` and `DSC_0123.xmp`; `DSC_0123-edit.jpg` does not match them. Supported original extensions: ARW, CR2, CR3, DNG, NEF, NRW, ORF, RAF, RW2, PEF, SRW, and XMP. Hidden files are included. The script stops if it finds no JPEGs or no RAW/XMP base name matches any JPEG, to catch a likely wrong-folder or naming mistake.

Each run gets its own quarantine directory and `manifest.csv` containing original and quarantine paths. **Check the quarantine before removing it manually.** Moving a file back will fail safely if a file with the same original path already exists.

## Command line

Run these in Windows PowerShell from the repository folder:

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\raw-cleanup.ps1 -JpegFolder 'C:\Job\Final JPEG' -RawFolder 'D:\Job\Original RAW' -PreviewOnly
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\raw-cleanup.ps1 -JpegFolder 'C:\Job\Final JPEG' -RawFolder 'D:\Job\Original RAW'
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\raw-cleanup.ps1 -RestoreFrom 'D:\Job\.raw-cleanup-quarantine\RUN_ID\manifest.csv'
```

The second command previews the candidates and asks for `MOVE`. For an explicitly authorized unattended run, add `-Apply` to skip the prompt; it still prints the plan. Paths containing spaces and `!` are supported. If your machine blocks unsigned PowerShell scripts, inspect the `.ps1` file and follow your organization's script policy.

## Limits

- A matching JPEG is identified only by filename, not image content or metadata.
- The preview is a snapshot; avoid editing either folder between preview and confirmation.
- Files are moved within the same parent location when possible, but a failed move is reported and is not counted as successful. Exit code `2` means at least one candidate failed; `1` means input or scan error.
- `manifest.csv` lists planned moves. During recovery, the script checks which files are actually in quarantine and skips the others.

