<div align="center">

# 🧹 DupClean

### Same bytes, twice the space. Pick one.

`photo.jpg` · `photo (1).jpg` · `photo_final_REAL.jpg`

**Find byte-identical files, review them, then send the extras to the Recycle Bin.**

![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-5391FE?logo=powershell&logoColor=white)
![Platform](https://img.shields.io/badge/platform-Windows-0078D6)
![License](https://img.shields.io/badge/license-MIT-green)

</div>

---

## 🔍 How it hunts

```mermaid
flowchart LR
    A[📁 Your folder] --> B{Same size?}
    B -- no --> C[😌 Left alone]
    B -- yes --> D{Same SHA-256?}
    D -- no --> C
    D -- yes --> E[📄 CSV report]
    E --> F[👀 You review]
    F --> G[♻️ Recycle Bin]
```

Only files that share a size get hashed, so time isn't wasted on files that can't possibly match. Names and dates don't matter. Contents do.

## 🚀 Quick start

```powershell
git clone https://github.com/pranjal-is-afk/DupClean.git
cd DupClean

# Allow scripts for this window only
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
```

### 1. Scan (read-only, apart from writing the report)

```powershell
.\Find-ExactDuplicates.ps1 -Root "D:\Media"
```

This creates `Exact-Duplicates-Report.csv` inside the scanned folder. To save it elsewhere:

```powershell
.\Find-ExactDuplicates.ps1 -Root "D:\Media" -ReportPath "C:\Temp\dupes.csv"
```

### 2. Review

Open the CSV. Each row pairs a **Keep** file with a **Duplicate**.

| Column | Meaning |
|---|---|
| `Group` | Files with the same number are identical |
| `Hash` | SHA-256 fingerprint |
| `SizeBytes` | Size of each copy |
| `Keep` | Suggested survivor (shortest full path) |
| `Duplicate` | Queued for removal |

**Want to save a file? Delete its row.** The shortest path isn't always the copy you care about.

### 3. Rehearse

```powershell
.\Remove-FromDuplicatesCsv.ps1 -CsvPath "D:\Media\Exact-Duplicates-Report.csv" -WhatIf
```

### 4. Clean

```powershell
.\Remove-FromDuplicatesCsv.ps1 -CsvPath "D:\Media\Exact-Duplicates-Report.csv"
```

Type `DELETE` (all caps) to confirm.

## 🛡️ Safety net

- ✅ The scanner never modifies or deletes your files.
- ✅ Nothing is removed if its **Keep** copy is missing.
- ✅ Rows where Keep and Duplicate are the same path are skipped.
- ✅ Empty files, system files, reparse points and the Recycle Bin are ignored. Hidden files aren't scanned.

## ⚠️ Read before you clean

- **USB drives and very large files may skip the Recycle Bin**, so deletion can be permanent.
- The cleanup script **does not re-hash files**. If anything changed since the scan, scan again.
- Identical doesn't mean unneeded. Games, apps and code projects often keep duplicate files on purpose, so **don't run this on system or program folders**.

## 📜 License

[MIT](LICENSE). Use it, fork it, declutter your life.
