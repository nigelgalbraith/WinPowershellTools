# WinPowershellTools

Menu-driven PowerShell toolkit for Windows administration, maintenance, and automation.

## Requirements

Windows 11 and Windows PowerShell 5.1. Run the toolkit from a trusted local checkout. The loader requests administrator privileges using Windows UAC. It does not change execution policy or bypass UAC. Defender, PrintManagement and other Windows components must be available for their respective tools.

## Run

From the repository root in Windows PowerShell:

```powershell
.\ToolLoader.ps1
```

Choose Printers, Security or Windows Updates. Option `0` in a tool returns to the main menu; `H` displays its configuration help. The main menu's `0` exits the loader.

Non-destructive checks (no service, registry or printer operations):

```powershell
.\ToolLoader.ps1 -ValidateOnly
.\tests\Test-Pipeline.ps1
```

The first command checks file loading, configuration types, command availability and pipeline references. It does not execute the status commands or pipelines. The second exercises argument resolution and the pipeline error path using harmless PowerShell commands. Neither is a substitute for Windows integration testing. Test changes on a disposable Windows VM first.

## Structure

- `ToolLoader.ps1`: shared discovery, elevation and main menu; no tool-specific switch statement.
- `constants/*Constants.psd1`: trusted declarative tool definitions, required commands, fixed parameters, actions and pipelines.
- `config/*Config.json`: editable application settings per tool. No model-specific directories.
- `doc/*Doc.json`: required fields, editable fields, example and descriptions, following TestingTools conventions.
- `modules/StateMachineUtils.psm1`: shared config validation, menu, argument resolution and pipeline runner.
- `modules/*Utils.psm1`: shared Windows operations and specialist tool functions.

To add a tool, add a `*Constants.psd1` definition, its JSON configuration and documentation, and a module for any specialist operations. The loader discovers definitions automatically; follow an existing tool's structure. See [PipelineContract](doc/PipelineContract.md).

## Backups and limitations

Backups are stored in a named folder beneath the current elevated user's Desktop. Existing Windows Update JSON and Security JSON backups retain their structure; existing printer ZIP files with the established prefixes are discovered. Only restore trusted local backups. Printer backups are verified before deletion, and archive extraction restricts filenames and extensions. Restore can still fail after changes, and Windows may not accept restored spool jobs. Print spooler Enable sets Automatic rather than reinstating an earlier startup configuration.

Security configuration enables protections, backs up selected settings, and verifies applied preferences and active antivirus/real-time protection. It does not offer a restore action. SmartScreen policy values are not proof of effective protection. Tamper protection and organisational policy can prevent changes.

Windows Update pause is performed in Windows Settings. Enabling removes the named legacy overrides after backup, and changes a disabled update service to Manual only after confirmation. Managed policies may reapply. Restoring a backup can reinstate update restrictions.

As in the latest uploaded utility implementations, there is no cross-process mutex or automatic operation-wide rollback. Do not run simultaneous instances. Failures can leave partial changes; backups remain available. The new loader uses a single elevated process for all tools; elevated modules are imported into that process's global scope. Use only trusted repository code and definitions. Do not execute arbitrary external definitions.

This refactor was reviewed statically in a Linux environment; Windows PowerShell 5.1 and Windows-specific integration tests have not been run.
