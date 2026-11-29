# NetFuse Reference & QA Tools

Python usage (when Pillow/NumPy installed):
```powershell
python tools/ref_compare.py crop --ref REF-D1 --region heart --out docs/evidence/<step>/theirs-heart.png
python tools/ref_compare.py sheet --ours docs/evidence/<step>/ours-home-dark.png --theirs docs/evidence/<step>/theirs-heart.png --out docs/evidence/<step>/sheet-home-dark.png
python tools/cvd_sim.py in.png protanopia out.png
```

Zero-dependency Windows PowerShell fallback (`System.Drawing`):
```powershell
pwsh -File tools/ref_compare.ps1 -Cmd crop -Ref REF-D1 -Region heart -Out docs/evidence/<step>/theirs-heart.png
pwsh -File tools/ref_compare.ps1 -Cmd sheet -Ours docs/evidence/<step>/ours-home-dark.png -Theirs docs/evidence/<step>/theirs-heart.png -Out docs/evidence/<step>/sheet-home-dark.png
pwsh -File tools/ref_compare.ps1 -Cmd cvd -Ours in.png -Kind protanopia -Out out.png
```

Reference crops are evidence only. They are never added to app assets, traced or reused.
