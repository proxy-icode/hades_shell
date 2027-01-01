function next(a, now) {
    const date = new Date(now);
    for (let i = 0; i <= 7; i++) {
        const d = new Date(date.getFullYear(), date.getMonth(), date.getDate()+i, a.hour, a.minute);
        if (+d > now && (!a.days || (a.days & (1 << d.getDay())))) return +d;
    }
    return 0;
}

function duration(sec) {
    return [Math.floor(sec/3600), Math.floor(sec/60)%60, sec%60]
        .map(x => String(x).padStart(2,"0")).join(":");
}
