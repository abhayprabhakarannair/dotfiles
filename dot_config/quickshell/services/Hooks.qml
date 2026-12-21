pragma Singleton

import Quickshell
import qs

Singleton {
    function run(name: string, env: var): void {
        const command = Config.hooks[name];
        if (!command)
            return;
        const environment = { OMDE_EVENT: name };
        for (const key in env ?? {})
            environment[key] = String(env[key]);
        Quickshell.execDetached({ command: ["sh", "-c", command], environment: environment });
    }
}
