import QtQuick
import QtTest
import "../quickshell/BatteryMetrics.js" as Metrics

TestCase {
    name: "BatteryMetrics"
    function test_status() {
        compare(Metrics.status(true,false,false,true,false),"Charging");
        compare(Metrics.status(false,true,false,false,false),"Discharging");
        compare(Metrics.status(false,false,true,true,false),"Plugged in · Full");
        compare(Metrics.status(false,false,false,true,true),"Capped");
    }
    function test_power() {
        compare(Metrics.watts(-13,0,true),13);
        compare(Metrics.watts(0,18,true),18);
        compare(Metrics.watts(0,18,false),0);
        compare(Metrics.watts(null,null,false),-1);
    }
}
