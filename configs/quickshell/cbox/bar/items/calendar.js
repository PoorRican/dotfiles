.pragma library

// Date arithmetic of the calendar drop-down. A date is { y, m, d }: year, month
// 0..11, day of month 1..31. Everything goes through UTC so that daylight-saving
// changes cannot shift a day. Weeks start on Monday and are numbered the ISO 8601
// way (week 1 holds the year's first Thursday).

var MS_PER_DAY = 86400000;

var MONTHS = ["January", "February", "March", "April", "May", "June", "July",
    "August", "September", "October", "November", "December"];

var WEEKDAYS = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"];

// The column heads of the calendar, as the mockup sets them.
var WEEKDAYS_SHORT = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];

function make(y, m, d) {
    return { y: y, m: m, d: d };
}

function fromUtc(ms) {
    var t = new Date(ms);
    return make(t.getUTCFullYear(), t.getUTCMonth(), t.getUTCDate());
}

function toUtc(date) {
    return Date.UTC(date.y, date.m, date.d);
}

function same(a, b) {
    return a !== null && b !== null && a.y === b.y && a.m === b.m && a.d === b.d;
}

function daysInMonth(y, m) {
    return new Date(Date.UTC(y, m + 1, 0)).getUTCDate();
}

// 0 = Monday .. 6 = Sunday.
function weekday(date) {
    return (new Date(toUtc(date)).getUTCDay() + 6) % 7;
}

function addDays(date, n) {
    return fromUtc(Date.UTC(date.y, date.m, date.d + n));
}

// The same day number `n` months on, or the month's last day when it is shorter.
function addMonths(date, n) {
    var months = date.y * 12 + date.m + n;
    var y = Math.floor(months / 12);
    var m = months - y * 12;
    return make(y, m, Math.min(date.d, daysInMonth(y, m)));
}

// { week: 1..53, year } of the ISO week the date falls in.
function isoWeek(date) {
    var thursday = toUtc(date) + (3 - weekday(date)) * MS_PER_DAY;
    var year = new Date(thursday).getUTCFullYear();
    var jan1 = Date.UTC(year, 0, 1);
    return { week: Math.floor((thursday - jan1) / MS_PER_DAY / 7) + 1, year: year };
}

// Six rows of one week each, so the panel never changes height:
// [{ week, days: [{ y, m, d, inMonth }] }], Monday first, starting with the week
// that holds the 1st of the month.
function monthGrid(y, m) {
    var first = make(y, m, 1);
    var start = addDays(first, -weekday(first));
    var rows = [];
    for (var r = 0; r < 6; ++r) {
        var days = [];
        for (var c = 0; c < 7; ++c) {
            var day = addDays(start, r * 7 + c);
            days.push({ y: day.y, m: day.m, d: day.d, inMonth: day.m === m && day.y === y });
        }
        rows.push({ week: isoWeek(days[0]).week, days: days });
    }
    return rows;
}

function pad2(n) {
    return n < 10 ? "0" + n : String(n);
}

// "2026-11-21"
function iso(date) {
    return date.y + "-" + pad2(date.m + 1) + "-" + pad2(date.d);
}
