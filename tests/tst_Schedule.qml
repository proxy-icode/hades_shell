import QtQuick
import QtTest
import "../quickshell/Schedule.js" as Schedule

TestCase {
    name: "Schedule"
    function test_midnight() {
        const start = +new Date(2027,0,1,23,59);
        compare(Schedule.next({hour:0, minute:1, days:0},start), +new Date(2027,0,2,0,1));
    }
    function test_recurrence() {
        const friday = +new Date(2027,0,1,7,30);
        compare(Schedule.next({hour:7, minute:30, days:62},friday), +new Date(2027,0,4,7,30));
        compare(Schedule.next({hour:7, minute:30, days:32},friday), +new Date(2027,0,8,7,30));
    }
    function test_format() { compare(Schedule.duration(3661),"01:01:01"); }
}
