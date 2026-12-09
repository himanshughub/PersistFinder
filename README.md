# PersistFinder
As the name suggests, this PowerShell script is designed to identify the presence and persistence mechanisms of an application on a Windows machine. It scans all accessible drives for files matching a specified name and detects associated persistence mechanisms, including registry entries, scheduled tasks, and running processes.

> [!NOTE]
> **This script only identifies persistence mechanisms and does not delete or remove anything from the system. Therefore, it is safe to run even on production machine.**

# PersistFinder
This PowerShell script search in all available drives for any matches of a specified file name and identifies associated persistence mechanisms, including files, shortcut, registry entries, scheduled tasks, browser extensions, running processes, etc.

# How to Run?
Copy and paste the script in the CrowdStrike RTR "Edit & run scripts" box and run the script with the timeout argument.

```-Timeout="800" ```

# Important Note
In the beginning of the script (Line 6), make sure to enter the common PUP/Malicious file name in the keyword field shown below for which you want to search persistence for before running the script.

```$keyword = "<FILE_NAME_GOES_HERE>"```

# Use Case
This script helps in finding persistence related to PUP or malicious files presence on the machine.


# Snapshot of Script Output:
![output_snap](https://github.com/himanshughub/PersistFinder/blob/main/Screenshot/PersistFinder_Script_Run_Output_Snapshot_1.png)
![output_snap](https://github.com/himanshughub/PersistFinder/blob/main/Screenshot/PersistFinder_Script_Run_Output_Snapshot_2.png)
