function read(text) {
    const tasks = JSON.parse(text);
    const ids = new Set();
    if (!Array.isArray(tasks)) throw new Error("Expected a list");
    for (const task of tasks) {
        if (!task || !Number.isSafeInteger(task.id) || task.id <= 0 || ids.has(task.id)
            || typeof task.text !== "string" || !task.text.trim() || typeof task.done !== "boolean")
            throw new Error("Invalid task");
        ids.add(task.id);
    }
    return tasks;
}

function add(tasks, text, id) {
    text = text.trim();
    return text ? tasks.concat([{ id, text, done: false }]) : tasks;
}

function toggle(tasks, id) {
    return tasks.map(t => t.id === id ? { id, text: t.text, done: !t.done } : t);
}

function remove(tasks, id) {
    return tasks.filter(t => t.id !== id);
}
