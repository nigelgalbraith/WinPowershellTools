# Pipeline execution contract

This is a lightweight PowerShell adaptation of the TestingTools configuration-driven design, not a port of its Python state machine. The tool definitions are trusted PowerShell data files imported using `Import-PowerShellDataFile`, with no executable script blocks or `Invoke-Expression`. JSON is configuration data only.

Each tool declares `CONFIG_PATH`, `CONFIG_DOC`, `TOOL_TYPE`, `REQUIRES_ADMIN`, `MODULE`, `VALIDATION_CONFIG`, `CONFIG`, `DEPENDENCIES`, `STATUS_FN_CONFIG`, `ACTIONS` and `PIPELINE_STATES`.

`VALIDATION_CONFIG` defines the exact fields of the JSON `general` object, their type (`FolderName` or `Integer`), target key in the runtime configuration, and bounds for integers. `CONFIG` contains fixed settings. The runtime configuration adds the actual computer name and Desktop backup path, expands environment variables in top-level fixed strings, and merges validated JSON settings. The loader passes that hashtable explicitly to actions and status functions.

## Actions and pipelines

`ACTIONS` maps numeric string menu keys to `Name`, `Color`, optional `Confirm`, and `ExecuteState`. Option `0` has a null state and returns to the loader. `H` is reserved for documentation. Menu order is numeric, not the data file's hashtable enumeration order.

`PIPELINE_STATES` maps state names to arrays of step dictionaries, for example:

```powershell
RESTART = @(
    @{
        Command = 'Restart-Service'
        Args = @{ Name = '@config.ServiceName' }
        Output = 'Host'
    }
)
```

Each step has a PowerShell command name, a named-argument hashtable, and an output mode (`Host`, `List`, `Table`, or `Discard`). A top-level argument value of `@config` supplies the complete runtime configuration, and `@config.Key` supplies a single configuration value. All other values are literals. Unknown configuration references throw. No nested interpolation, expression evaluation, result dependency DSL or automatic rollback is implemented.

The loader checks command availability and resolves references without invoking commands during validation. On user selection, the runner confirms when required, then executes each step using named splatting and the call operator. It stops on the first terminating error (non-terminating errors in the runner are promoted to terminating errors). Unlike the TestingTools contract, subsequent independent steps are not executed after failure. Operations requiring cleanup or conditional processing use specialist functions with `try`/`finally`, such as preserving the spooler's running state; restoration prompts remain in the specialist functions. The status command must return a dictionary for the menu; errors are displayed as status messages.

All three current tools require administrator privileges. The loader elevates once. Shared modules are imported before specialist modules so their exported commands are available in the loader process. The executable command names and fixed parameters are trusted repository data, not user-entered JSON.
