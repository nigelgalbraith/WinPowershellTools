# WinPowershellTools

Menu-driven PowerShell toolkit for Windows administration, maintenance and automation.

The toolkit uses a configuration-driven architecture with reusable execution steps, grouped pipelines and shared utility modules.

## Requirements

- Windows 11.
- Windows PowerShell 5.1.
- Administrator privileges.
- Microsoft Defender and PrintManagement components for their respective tools.
- PrintBRM for printer configuration backup and restoration.

Run the toolkit from a trusted local repository.

## Running the Toolkit

Double-click:

```text
Start-Tools.bat
```

Alternatively, from Windows PowerShell in the repository root:

```powershell
.\ToolLoader.ps1
```

The loader requests administrator privileges through Windows UAC when required.

## Available Tools

### Printer Management

- View Print Spooler status.
- View installed printers.
- View installed printer drivers.
- View pending print jobs.
- Enable and disable the Print Spooler.
- Start, stop and restart the Print Spooler.
- Back up and clear print queues.
- Restore print queues.
- Remove installed printers.
- Remove unused printer drivers.
- Reset the printing system.
- Perform a full printer reset.
- Back up and restore printer configuration.
- Open the backup folder.

The standard printing system reset retains installed printers and drivers.

The full printer reset removes installed printer queues and attempts to remove unused printer drivers.

### Windows Security

- View Microsoft Defender status.
- View SmartScreen status.
- Enable individual security protections.
- Enable all configured security protections.
- Manage protection through Windows Security settings.
- Back up security configuration.
- Open the backup folder.

Automated antivirus disabling is not included.

### Windows Updates

- View Windows Update status.
- Enable automatic Windows Updates.
- Disable automatic Windows Updates.
- Enable the Windows Update service.
- Start, stop and restart the Windows Update service.
- Remove legacy Windows Update overrides.
- Pause updates through Windows Settings.
- Enable all configured update controls.
- Disable automatic updates and stop the update service.
- View Windows build information.
- View PowerShell execution policies.
- Back up and restore Windows Update configuration.
- Open Windows Update settings.
- Open the backup folder.

Windows may restart the update service when required.

## Menu Navigation

Each tool provides the following standard options:

- `H` - View configuration help.
- `0` - Return to the main menu.

Option `0` in the main menu exits the toolkit.

## Repository Structure

```text
WinPowershellTools/
├── Start-Tools.bat
├── ToolLoader.ps1
├── README.md
├── config/
│   ├── PrintersConfig.json
│   ├── SecurityConfig.json
│   └── WindowsUpdatesConfig.json
├── constants/
│   ├── PrintersConstants.psd1
│   ├── SecurityConstants.psd1
│   └── WindowsUpdatesConstants.psd1
├── doc/
│   ├── PrintersDoc.json
│   ├── SecurityDoc.json
│   └── WindowsUpdatesDoc.json
├── modules/
│   ├── SystemUtils.psm1
│   ├── DisplayUtils.psm1
│   ├── FileUtils.psm1
│   ├── JsonUtils.psm1
│   ├── ZipUtils.psm1
│   ├── ServiceUtils.psm1
│   ├── RegistryUtils.psm1
│   ├── StateMachineUtils.psm1
│   ├── PrintersUtils.psm1
│   ├── SecurityUtils.psm1
│   └── WindowsUpdatesUtils.psm1
└── tests/
    └── Test-Pipeline.ps1
```

## Architecture

### Tool Loader

`ToolLoader.ps1` provides:

- Automatic tool discovery.
- Administrator elevation.
- Shared module loading.
- Main menu generation.
- Configuration validation.
- Tool selection and execution.

The loader contains no tool-specific execution logic.

### Tool Constants

Each tool has a corresponding PowerShell data file in
the `constants` directory.

All constants files use the following structure:

| Section | Purpose |
|---|---|
| TOOL_TYPE | Tool name |
| DESCRIPTION | Tool description |
| CONFIG_PATH | Editable configuration file |
| CONFIG_DOC | Configuration documentation |
| REQUIRES_ADMIN | Administrator requirement |
| MODULE | Specialist utility module |
| VALIDATION_CONFIG | Configuration validation rules |
| CONFIG | Fixed configuration constants |
| DEPENDENCIES | Required commands |
| STATUS_FN_CONFIG | Menu status function |
| ACTIONS | Menu actions and confirmations |
| PIPELINE_STEPS | Reusable execution steps |
| PIPELINE_STATES | Grouped execution steps |

### Configuration

JSON files in the `config` directory contain user-editable
application settings.

Configuration files contain no executable code.

Example:

```json
{
    "general": {
        "backup_folder": "PrinterBackups",
        "menu_width": 60
    }
}
```

Configuration values are validated and combined with the
fixed configuration constants before tool execution.

### Configuration Documentation

Each tool has a corresponding JSON documentation file in
the `doc` directory.

Documentation follows the TestingTools conventions:

- FIXED_FIELDS
- EDITABLE_FIELDS
- EXAMPLE
- DESCRIPTION

Configuration documentation is available through the
standard `H` menu option.

### Pipeline Steps

Each execution step is defined once in PIPELINE_STEPS.

```powershell
'PIPELINE_STEPS' = @{
    'STOP_SERVICE' = @{
        'Command' = 'Stop-Service'
        'Args' = @{
            'Name' = '@config.ServiceName'
        }
        'Output' = 'Host'
    }
    'START_SERVICE' = @{
        'Command' = 'Start-Service'
        'Args' = @{
            'Name' = '@config.ServiceName'
        }
        'Output' = 'Host'
    }
}
```

A step contains:

- Command: PowerShell command or utility function.
- Args: Named command arguments.
- Output: Output presentation mode.

Supported output modes:

- Host
- List
- Table
- Discard

Configuration references use:

```text
@config
@config.PropertyName
```

The first passes the complete configuration dictionary.
The second passes an individual configuration value.

### Pipeline States

Pipeline states group reusable execution steps into
individual or combined operations.

```powershell
'PIPELINE_STATES' = @{
    'STOP' = @(
        'STOP_SERVICE'
    )
    'START' = @(
        'START_SERVICE'
    )
    'RESTART' = @(
        'STOP_SERVICE'
        'START_SERVICE'
    )
}
```

Steps execute in their declared order.

Combined operations reuse existing steps rather than
duplicating execution logic in specialist functions.

### Utility Modules

Shared modules provide reusable Windows, filesystem,
registry, service, JSON and archive operations.

Specialist modules provide individual tool-specific
operations.

Utility functions receive configuration through explicit
parameters rather than accessing script-level configuration
constants.

Native PowerShell commands are preferred wherever practical.

## Adding a New Tool

Add the following files:

```text
constants/NewToolConstants.psd1
config/NewToolConfig.json
doc/NewToolDoc.json
modules/NewToolUtils.psm1
```

Define the tool information, configuration validation,
dependencies, status function, menu actions, reusable
execution steps and pipeline states.

Implement any required specialist functions in the
corresponding utility module.

Follow the structure of an existing tool.

The loader discovers new tool definitions automatically.
No changes to ToolLoader.ps1 are required.

## Coding Conventions

- Windows PowerShell 5.1 compatibility.
- Four-space indentation.
- Consistent section comment separators.
- Uppercase script-level configuration constants.
- Uppercase pipeline step and state names.
- PowerShell Verb-Noun function names.
- Single quotes for static strings.
- Double quotes for interpolated strings.
- Explicit configuration parameter passing.
- No blank lines inside functions.
- Reusable execution steps.
- Grouped pipelines for combined operations.
- Native PowerShell commands wherever practical.
- Explicit module exports.
- Terminating errors for administrative operations.
- No credentials or machine-specific information in
  repository configuration.

Standard section comments:

```powershell
# ==================================================
# SECTION NAME
# ==================================================
```

Standard subsection comments:

```powershell
# --------------------------------------------------
# SUBSECTION NAME
# --------------------------------------------------
```

## Backups

Backups are stored beneath the current elevated user's
Desktop.

Default backup directories:

```text
PrinterBackups/
SecurityBackups/
WindowsUpdateBackups/
```

Existing backups are retained.

Printer backups include:

- ZIP archives containing print queue files.
- PrintBRM printer configuration exports.

Security backups contain selected Defender preferences
and SmartScreen registry settings.

Windows Update backups contain registry and service
configuration snapshots.

Only restore trusted local backups.

Backup files may contain computer-specific information,
printer details or print job contents. Do not commit
generated backups to the public repository.

## Validation and Testing

Validate tool definitions and configuration:

```powershell
.\ToolLoader.ps1 -ValidateOnly
```

Run pipeline tests:

```powershell
.\tests\Test-Pipeline.ps1
```

Definition validation checks:

- Tool discovery.
- Configuration loading.
- Configuration validation.
- Required command availability.
- Pipeline step references.
- Pipeline state references.
- Configuration argument references.
- Supported output modes.
- Configuration documentation readability.

Validation does not execute administrative pipelines.

Test administrative operations on a disposable Windows
virtual machine before using them on production computers.

## Limitations

- Windows PowerShell 5.1 runtime testing is required.
- Automatic operation-wide rollback is not implemented.
- Concurrent toolkit instances are not prevented.
- Failed pipelines may leave earlier changes applied.
- Printer configuration backup requires PrintBRM.
- Printer configuration restoration may not recover
  every printer or driver.
- Windows may reject restored print queue files.
- Protected or in-use printer drivers may remain installed.
- Security configuration backups do not currently have
  a restore operation.
- SmartScreen registry policies do not necessarily
  represent effective protection.
- Tamper Protection and managed policies may prevent
  security configuration changes.
- Windows Update policies may be reapplied by Group Policy.
- Disabling automatic updates does not permanently disable
  the Windows Update service.
- Restoring Windows Update backups may reinstate previous
  update restrictions.

Install Windows security updates regularly.

## Repository Security

The toolkit executes administrative commands from trusted
local tool definitions.

Do not execute untrusted modules or definitions.

Do not include credentials, API keys, private network
information, generated backups or machine-specific
configuration in the public repository.