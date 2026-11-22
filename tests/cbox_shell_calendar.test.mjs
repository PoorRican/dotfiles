// The date arithmetic behind the cbox bar's calendar drop-down
// (configs/quickshell/cbox/bar/items/calendar.js): ISO week numbers, Monday-first
// month grids, month and day stepping.
//
// Run: cd tests && bun test
//
// calendar.js is a QML JavaScript library (`.pragma library`), so it is loaded
// as text and evaluated as plain JavaScript here.
import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";

const source = readFileSync(new URL("../configs/quickshell/cbox/bar/items/calendar.js", import.meta.url), "utf8")
    .replace(/^\.pragma library\s*$/m, "");
const Cal = new Function(`${source}; return { make, same, daysInMonth, weekday, addDays, addMonths, isoWeek, monthGrid, pad2, iso, MONTHS, WEEKDAYS };`)();

const d = (y, m, day) => Cal.make(y, m - 1, day);

describe("isoWeek", () => {
    test.each([
        // [date, week, ISO year]
        [[2026, 11, 21], 47, 2026],
        [[2026, 1, 1], 1, 2026],
        [[2026, 12, 31], 53, 2026],
        [[2027, 1, 1], 53, 2026],
        [[2027, 1, 4], 1, 2027],
        [[2020, 12, 31], 53, 2020],
        [[2021, 1, 3], 53, 2020],
        [[2021, 1, 4], 1, 2021],
        [[2024, 12, 29], 52, 2024],
        [[2024, 12, 30], 1, 2025],
        [[2016, 1, 3], 53, 2015],
        [[2024, 2, 29], 9, 2024],
    ])("%p is week %p of %p", ([y, m, day], week, year) => {
        expect(Cal.isoWeek(d(y, m, day))).toEqual({ week, year });
    });
});

describe("weekday", () => {
    test("is 0 for Monday and 6 for Sunday", () => {
        expect(Cal.weekday(d(2026, 11, 16))).toBe(0);
        expect(Cal.weekday(d(2026, 11, 21))).toBe(5);
        expect(Cal.weekday(d(2026, 11, 22))).toBe(6);
    });
});

describe("addDays and addMonths", () => {
    test("days cross month, year and daylight-saving boundaries", () => {
        expect(Cal.addDays(d(2026, 11, 30), 1)).toEqual(d(2026, 12, 1));
        expect(Cal.addDays(d(2026, 12, 31), 1)).toEqual(d(2027, 1, 1));
        expect(Cal.addDays(d(2026, 3, 1), -1)).toEqual(d(2026, 2, 28));
        expect(Cal.addDays(d(2026, 3, 8), 1)).toEqual(d(2026, 3, 9));
        expect(Cal.addDays(d(2026, 11, 1), 1)).toEqual(d(2026, 11, 2));
        expect(Cal.addDays(d(2026, 11, 21), 7)).toEqual(d(2026, 11, 28));
        expect(Cal.addDays(d(2026, 11, 21), -365)).toEqual(d(2025, 11, 21));
    });

    test("months keep the day number, or end on the month's last day", () => {
        expect(Cal.addMonths(d(2026, 1, 31), 1)).toEqual(d(2026, 2, 28));
        expect(Cal.addMonths(d(2028, 1, 31), 1)).toEqual(d(2028, 2, 29));
        expect(Cal.addMonths(d(2026, 3, 31), -1)).toEqual(d(2026, 2, 28));
        expect(Cal.addMonths(d(2026, 11, 21), 1)).toEqual(d(2026, 12, 21));
        expect(Cal.addMonths(d(2026, 12, 21), 1)).toEqual(d(2027, 1, 21));
        expect(Cal.addMonths(d(2026, 1, 15), -1)).toEqual(d(2025, 12, 15));
        expect(Cal.addMonths(d(2026, 11, 21), 12)).toEqual(d(2027, 11, 21));
        expect(Cal.addMonths(d(2026, 11, 21), -24)).toEqual(d(2024, 11, 21));
    });

    test("daysInMonth knows leap years", () => {
        expect(Cal.daysInMonth(2028, 1)).toBe(29);
        expect(Cal.daysInMonth(2026, 1)).toBe(28);
        expect(Cal.daysInMonth(2026, 10)).toBe(30);
        expect(Cal.daysInMonth(2026, 11)).toBe(31);
    });
});

describe("monthGrid", () => {
    test("November 2026 starts on the Monday of week 44 and always has six rows", () => {
        const rows = Cal.monthGrid(2026, 10);
        expect(rows).toHaveLength(6);
        expect(rows.map(r => r.week)).toEqual([44, 45, 46, 47, 48, 49]);
        expect(rows[0].days.map(x => [x.m, x.d, x.inMonth])).toEqual([
            [9, 26, false], [9, 27, false], [9, 28, false], [9, 29, false], [9, 30, false], [9, 31, false], [10, 1, true],
        ]);
        expect(rows[5].days.map(x => x.d)).toEqual([30, 1, 2, 3, 4, 5, 6]);
        expect(rows.flatMap(r => r.days).filter(x => x.inMonth)).toHaveLength(30);
    });

    test("a month that starts on a Monday has no leading days", () => {
        const rows = Cal.monthGrid(2021, 1);
        expect(rows[0].days[0]).toEqual({ y: 2021, m: 1, d: 1, inMonth: true });
        expect(rows[0].week).toBe(5);
        expect(rows.flatMap(r => r.days).filter(x => x.inMonth)).toHaveLength(28);
    });

    test("January's first row carries the previous year's last week when it must", () => {
        const rows = Cal.monthGrid(2021, 0);
        expect(rows[0].week).toBe(53);
        expect(rows[0].days[0]).toEqual({ y: 2020, m: 11, d: 28, inMonth: false });
        expect(rows[1].week).toBe(1);
    });

    test("every row is seven consecutive days", () => {
        const days = Cal.monthGrid(2028, 1).flatMap(r => r.days);
        expect(days).toHaveLength(42);
        for (let i = 1; i < days.length; ++i)
            expect(Cal.addDays(days[i - 1], 1)).toEqual({ y: days[i].y, m: days[i].m, d: days[i].d });
    });
});

describe("formatting helpers", () => {
    test("pad2 and iso", () => {
        expect(Cal.pad2(4)).toBe("04");
        expect(Cal.pad2(12)).toBe("12");
        expect(Cal.iso(d(2026, 1, 9))).toBe("2026-01-09");
    });

    test("names", () => {
        expect(Cal.MONTHS).toHaveLength(12);
        expect(Cal.WEEKDAYS).toEqual(["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]);
    });
});
