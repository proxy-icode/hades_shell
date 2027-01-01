function watts(rate, fallback, active) {
    if (Number.isFinite(rate) && (rate !== 0 || !active)) return Math.abs(rate);
    if (Number.isFinite(fallback) && fallback >= 0) return fallback;
    return Number.isFinite(rate) ? Math.abs(rate) : -1;
}

function status(charging, discharging, full, plugged, capped) {
    if (charging) return "Charging";
    if (discharging) return "Discharging";
    if (plugged && capped) return "Capped";
    if (plugged && full) return "Plugged in · Full";
    return plugged ? "Plugged in" : "Idle";
}
