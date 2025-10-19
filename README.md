# 🎞️ Convert DNG to XMP Preset

A lightweight PowerShell utility to **convert Adobe DNG camera presets** into **XMP format** — ready to import into **Lightroom Classic** or **Adobe Camera Raw**.  
It automatically applies a consistent naming convention and preset grouping structure.

---

## 🚀 Features

- ✅ Converts `.dng` → `.xmp` automatically using **ExifTool**  
- ✅ Names the output as **`GroupName - DNGName.xmp`**  
- ✅ Automatically sets:
  - `crs:Name` → `GroupName - DNGName`
  - `crs:SortName` → `GroupName - DNGName`
  - `crs:Cluster` → `GroupName`
  - `<crs:Group><rdf:Alt><rdf:li>` → `GroupName`
- ✅ Compatible with **PowerShell 5 (Windows built-in)**
- ✅ Optional recursive mode (process all subfolders)
- ✅ Works out-of-the-box — no manual editing needed

---

## 🧩 Folder Structure

```
preset/
│
├── Convert-DNGtoXMP.ps1     ← main PowerShell script
├── convert-dng-to-xmp.bat   ← easy-to-use batch launcher
│
├── dng/                     ← put your .dng preset files here
│   └── MyPreset.dng
│
└── xmp/                     ← output .xmp files will appear here
    └── MyGroup - MyPreset.xmp
```

---

## ⚙️ Requirements

- **Windows PowerShell 5.1** (default on Windows 10/11)
- **ExifTool** – must be available in the same folder or in system PATH  
  👉 [Download ExifTool](https://exiftool.org/)

---

## 🖥️ Usage

### Option 1 — Run the Batch Launcher

Simply double-click `convert-dng-to-xmp.bat`, then follow the prompts.

```
=========================================
  Convert all .DNG files to .XMP Presets
=========================================

Enter preset group name (e.g., Rifky Presets): MyGroup
Process subfolders (Y/N)? [N]: N
```

Output example:
```
OK: .\xmp\MyGroup - MyPreset.xmp
Done. XMP files are in .\xmp
```

---

### Option 2 — Run the PowerShell Script Directly

```powershell
powershell -ExecutionPolicy Bypass -File ".\Convert-DNGtoXMP.ps1" -GroupName "MyGroup"
```

Optional parameters:
| Parameter | Description |
|------------|-------------|
| `-InFolder` | Source folder for `.dng` files (default: `.\dng`) |
| `-OutFolder` | Output folder for `.xmp` files (default: `.\xmp`) |
| `-GroupName` | Name of the preset group |
| `-Recurse` | Include subfolders recursively |

Example:
```powershell
powershell -ExecutionPolicy Bypass -File ".\Convert-DNGtoXMP.ps1" -GroupName "My Presets" -Recurse
```

---

## 📄 Example Output

**Filename:**  
```
MyGroup - Sunset.xmp
```

**Inside the XMP file:**
```xml
<rdf:Description
    xmlns:crs="http://ns.adobe.com/camera-raw-settings/1.0/"
    crs:Name="MyGroup - Sunset"
    crs:Cluster="MyGroup"
    crs:SortName="MyGroup - Sunset">
  <crs:Group>
    <rdf:Alt>
      <rdf:li xml:lang="x-default">MyGroup</rdf:li>
    </rdf:Alt>
  </crs:Group>
</rdf:Description>
```

---

## 🧠 Tips

- Make sure `.dng` files actually contain preset data (not just raw photos).  
- Use **ASCII hyphen `-`**, not an en-dash `–`, in your GroupName for maximum compatibility.  
- If you get permission errors, right-click the folder → “Run PowerShell as Administrator.”  
- You can easily customize default folders in the `.ps1` script (`$InFolder`, `$OutFolder`).

---

## 🧰 Credits

- Script by **Arindra Rifky Saputra (Rifky)**  
- Built with **PowerShell** and **ExifTool**
- Compatible with **Adobe Lightroom Classic** and **Adobe Camera Raw**

---

## 📝 License

This project is released under the **MIT License** — free to use and modify.
