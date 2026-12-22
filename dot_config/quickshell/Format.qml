pragma Singleton

import Quickshell

Singleton {
    function oneLine(text: string): string {
        return text.replace(/[\r\n\t]+/g, " ");
    }

    function truncate(text: string, length: int): string {
        return text.length > length ? text.slice(0, length - 1) + "…" : text;
    }

    function headline(notification: var): string {
        return (notification.appName ? notification.appName + ": " : "") + notification.summary;
    }

    function percent(fraction: real): string {
        return Math.round(fraction * 100) + "%";
    }

    function mebibytes(mib: real): string {
        return mib >= 1024 ? (mib / 1024).toFixed(1) + "G" : Math.round(mib) + "M";
    }

    function elapsed(start: real, now: date): string {
        const total = Math.max(0, Math.floor((now.getTime() - start) / 1000));
        const pad = n => String(n).padStart(2, "0");
        const minutes = Math.floor(total / 60);
        return minutes >= 60
            ? Math.floor(minutes / 60) + ":" + pad(minutes % 60) + ":" + pad(total % 60)
            : minutes + ":" + pad(total % 60);
    }

    function duration(seconds: real): string {
        return Math.floor(seconds / 3600) + "h "
            + String(Math.floor(seconds % 3600 / 60)).padStart(2, "0") + "m";
    }
}
