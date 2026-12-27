// SPDX-License-Identifier: GPL-3.0-or-later
.pragma library

function read(value) {
    try {
        const paths = JSON.parse(value);
        return Array.isArray(paths) ? paths.filter(p => typeof p === "string" && p.startsWith("/")) : [];
    } catch (error) {
        return [];
    }
}

function remember(list, path, limit) {
    return [path].concat(list.filter(p => p !== path)).slice(0, limit);
}

function pick(paths, visited, current) {
    let pool = paths.filter(p => !visited.includes(p) && p !== current);
    if (!pool.length)
        pool = paths.filter(p => p !== current);
    return pool.length ? pool[Math.floor(Math.random() * pool.length)] : paths[0];
}

function mark(paths, visited, path) {
    const valid = new Set(paths);
    const remaining = visited.filter(p => valid.has(p));
    return remaining.length >= paths.length ? [path] : remember(remaining, path, paths.length);
}
