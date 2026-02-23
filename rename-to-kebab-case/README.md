# Rename to Kebab-Case

A PowerShell script that recursively renames files in a directory to a standardized, URL-friendly **kebab-case** format. 

## Features

- **Standardized Formatting:** Converts spaces and underscores to hyphens (`-`), makes all characters lowercase, and removes any special or non-alphanumeric characters.
- **Smart Idempotency Cache:** Uses a local `.rename_cache` file to track already processed files. This significantly boosts performance on subsequent runs by skipping files that have already been renamed.
- **Collision Handling:** Automatically appends an incrementing number suffix (e.g., `-1`, `-2`) to prevent overwriting files if a naming conflict occurs.
- **Case-Insensitive Workarounds:** Smoothly handles Windows' case-insensitive file system constraints by using a temporary rename step when simply changing a file's casing.
- **Simulation Mode:** Includes a `-WhatIf` parameter to preview changes without actually modifying any files on the disk.

## Usage

You can run the script from your PowerShell console. By default, it runs in the current directory.

```powershell
.\rename-to-kebab-case.ps1
```

### Parameters

* **`-TargetDirectory <String>`**
  The path to the directory containing the files you want to rename. If not provided, it defaults to the current directory (`.\`).
  *Example:* `.\rename-to-kebab-case.ps1 -TargetDirectory "C:\MyFiles"`

* **`-WhatIf`**
  Activates Simulation Mode. It prints out the old and new filenames to the console, showing you exactly what *would* happen, without actually moving or renaming any files.
  *Example:* `.\rename-to-kebab-case.ps1 -WhatIf`

* **`-RunInScriptFolder`**
  Forces the script to run in the exact folder where the script file is located, completely ignoring the `-TargetDirectory` parameter.
  *Example:* `.\rename-to-kebab-case.ps1 -RunInScriptFolder`

## Examples

**Example 1: Preview changes in a specific directory**
```powershell
.\rename-to-kebab-case.ps1 -TargetDirectory "D:\Photos" -WhatIf
```

**Example 2: Rename files in the script's own directory**
```powershell
.\rename-to-kebab-case.ps1 -RunInScriptFolder
```

## How it works

When the script encounters a file named `My Awesome Picture_2023!.JPG`, the following transformations occur:
1. Lowers the case: `my awesome picture_2023!.jpg`
2. Converts spaces and underscores to hyphens: `my-awesome-picture-2023!.jpg`
3. Removes special characters: `my-awesome-picture-2023.jpg`

If `my-awesome-picture-2023.jpg` already exists in the same folder, it handles the collision by safely renaming it to `my-awesome-picture-2023-1.jpg`.

## Notes
- The script automatically excludes itself and its `.rename_cache` file from the renaming process.
- If a filename consists purely of special characters and results in an empty string after filtering, it will default to `"file"`.
