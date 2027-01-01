pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "TodoList.js" as Tasks

Singleton {
    id: root
    property var tasks: []
    property double nextId: 1
    property bool ready: false
    property string error: ""
    property bool saving: false
    property bool dirty: false

    function add(text) {
        if (!ready || !text.trim()) return false;
        save(Tasks.add(tasks, text, nextId++));
        return true;
    }
    function toggle(id) { save(Tasks.toggle(tasks, id)); }
    function remove(id) { save(Tasks.remove(tasks, id)); }

    // Coalesce edits from all outputs while an atomic write is in flight.
    function save(list) {
        if (!ready) return;
        tasks = list;
        dirty = true;
        if (saving) return;
        error = "";
        dirty = false;
        saving = true;
        store.setText(JSON.stringify(tasks));
    }

    FileView {
        id: store
        path: Quickshell.statePath("todos.json")
        preload: true
        atomicWrites: true
        printErrors: false
        onLoaded: {
            if (root.ready) return;
            try {
                root.tasks = Tasks.read(text());
                root.nextId = root.tasks.reduce((n, task) => Math.max(n, task.id + 1), 1);
                root.ready = true;
            } catch (e) { root.error = "Invalid todos.json"; }
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) root.ready = true;
            else root.error = "Cannot read tasks";
        }
        onSaved: {
            root.saving = false;
            if (root.dirty) root.save(root.tasks);
        }
        onSaveFailed: {
            root.saving = false;
            root.error = "Save failed · Retry";
        }
    }
}
