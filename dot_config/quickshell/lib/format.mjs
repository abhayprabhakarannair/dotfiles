export function oneLine(text) {
    return text.replace(/[\r\n\t]+/g, " ");
}

export function truncate(text, length) {
    return text.length > length ? text.slice(0, length - 1) + "…" : text;
}

export function headline(notification) {
    return (notification.appName ? notification.appName + ": " : "") + notification.summary;
}

export function percent(fraction) {
    return Math.round(fraction * 100) + "%";
}

export function mebibytes(mib) {
    return mib >= 1024 ? (mib / 1024).toFixed(1) + "G" : Math.round(mib) + "M";
}

export function elapsed(start, now) {
    const total = Math.max(0, Math.floor((now.getTime() - start) / 1000));
    const pad = n => String(n).padStart(2, "0");
    const minutes = Math.floor(total / 60);
    return minutes >= 60
        ? Math.floor(minutes / 60) + ":" + pad(minutes % 60) + ":" + pad(total % 60)
        : minutes + ":" + pad(total % 60);
}

export function duration(seconds) {
    return Math.floor(seconds / 3600) + "h "
        + String(Math.floor(seconds % 3600 / 60)).padStart(2, "0") + "m";
}
