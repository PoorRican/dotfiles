import { describe, expect, test } from "bun:test";
import { readFileSync } from "node:fs";

import * as Idle from "../configs/quickshell/cbox/display/hypridle.mjs";

const packaged = readFileSync(new URL("../configs/hypr/hypridle.conf", import.meta.url), "utf8");

describe("parse of the packaged hypridle.conf", () => {
    test("finds the lock (600 s) and display-off (900 s) timeouts", () => {
        const found = Idle.parse(packaged);
        expect(found.ok).toBe(true);
        expect(found.lock.seconds).toBe(600);
        expect(found.display.seconds).toBe(900);
        expect(found.lock.line).toBeLessThan(found.display.line);
    });
});

describe("override", () => {
    test("with the packaged values it is the packaged config, byte for byte", () => {
        const made = Idle.override(packaged, 600, 900);
        expect(made.ok).toBe(true);
        expect(made.text).toBe(packaged);
    });

    test("changes exactly the two numbers", () => {
        const made = Idle.override(packaged, 1800, 2700);
        expect(made.ok).toBe(true);
        const a = packaged.split("\n");
        const b = made.text.split("\n");
        expect(b.length).toBe(a.length);
        const diff = a.map((l, i) => [l, b[i], i]).filter(([x, y]) => x !== y);
        expect(diff.map(([x, y]) => [x.trim(), y.trim()])).toEqual([["timeout = 600", "timeout = 1800"], ["timeout = 900", "timeout = 2700"]]);
    });

    test("keeps CRLF line ends, trailing comments and a missing final newline", () => {
        const text = "listener {\r\n  timeout = 600 # lock\r\n  on-timeout = hyprlock\r\n}\r\nlistener {\r\n  timeout=900\r\n  on-timeout = hyprctl dispatch dpms off\r\n}";
        const made = Idle.override(text, 120, 240);
        expect(made.ok).toBe(true);
        expect(made.text).toBe(text.replace("600 # lock", "120 # lock").replace("timeout=900", "timeout=240"));
    });

    test("is idempotent: parse(override(x)) holds the new values and derives from the packaged config", () => {
        const made = Idle.override(packaged, 1200, 1500);
        const again = Idle.parse(made.text);
        expect([again.lock.seconds, again.display.seconds]).toEqual([1200, 1500]);
        expect(Idle.derivedFrom(made.text, packaged)).toBe(true);
        expect(Idle.derivedFrom(made.text + "# edited\n", packaged)).toBe(false);
    });

    test("never touches the general block, the lock or dpms commands", () => {
        const made = Idle.override(packaged, 60, 60).text;
        for (const needle of ["ignore_systemd_inhibit = true", "lock_cmd = pidof hyprlock || /usr/bin/hyprlock", "before_sleep_cmd = loginctl lock-session", `after_sleep_cmd = /usr/bin/hyprctl dispatch 'hl.dsp.dpms({action = "on"})'`, `on-timeout = /usr/bin/hyprctl dispatch 'hl.dsp.dpms({action = "off"})'`, `on-resume = /usr/bin/hyprctl dispatch 'hl.dsp.dpms({action = "on"})'`])
            expect(made).toContain(needle);
    });
});

describe("validate", () => {
    test("accepts the packaged values and equal timers", () => {
        expect(Idle.validate(600, 900).ok).toBe(true);
        expect(Idle.validate(60, 60).ok).toBe(true);
        expect(Idle.validate(60, 86400).ok).toBe(true);
    });
    test.each([
        [59, 900, /at least 1 minute/],
        [0, 900, /at least 1 minute/],
        [-60, 900, /at least 1 minute/],
        [600, 599, /not be earlier/],
        [600, 86401, /at most 1440/],
        [600.5, 900, /whole/],
        [NaN, 900, /whole/],
        [600, undefined, /whole/],
        ["600", 900, /whole/],
    ])("rejects %p / %p", (lock, display, message) => {
        const result = Idle.validate(lock, display);
        expect(result.ok).toBe(false);
        expect(result.message).toMatch(message);
    });
    test("override refuses what validate refuses and writes nothing", () => {
        const made = Idle.override(packaged, 30, 900);
        expect(made.ok).toBe(false);
        expect(made.text).toBe("");
    });
});

describe("shapes it refuses to guess", () => {
    test("no listeners", () => expect(Idle.parse("general {\n}\n").ok).toBe(false));
    test("two lock listeners", () => {
        const twice = packaged + "\nlistener {\n    timeout = 300\n    on-timeout = hyprlock\n}\n";
        const result = Idle.parse(twice);
        expect(result.ok).toBe(false);
        expect(result.message).toMatch(/found 2/);
    });
    test("a lock listener that also suspends", () => {
        const text = "listener {\n timeout = 600\n on-timeout = hyprlock && systemctl suspend\n}\nlistener {\n timeout = 900\n on-timeout = hyprctl dispatch dpms off\n}\n";
        const result = Idle.parse(text);
        expect(result.ok).toBe(false);
        expect(result.message).toMatch(/suspends/);
    });
    test("a separate suspend listener is left alone", () => {
        const text = packaged + "\nlistener {\n    timeout = 1800\n    on-timeout = systemctl suspend\n}\n";
        const made = Idle.override(text, 700, 800);
        expect(made.ok).toBe(true);
        expect(made.text).toContain("timeout = 1800\n    on-timeout = systemctl suspend");
        expect(made.text).toContain("timeout = 700");
    });
    test("non numeric timeout", () => {
        expect(Idle.parse(packaged.replace("timeout = 600", "timeout = $lock")).ok).toBe(false);
    });
    test("override on an unusable packaged config says so", () => {
        const made = Idle.override("general {\n}\n", 600, 900);
        expect(made.ok).toBe(false);
        expect(made.message).toMatch(/packaged hypridle.conf/);
    });
});

describe("minutes", () => {
    test("secondsFor keeps untouched odd timeouts", () => {
        expect(Idle.secondsFor(10, 600)).toBe(600);
        expect(Idle.secondsFor(2, 90)).toBe(90);
        expect(Idle.secondsFor(3, 90)).toBe(180);
        expect(Idle.minutesOf(900)).toBe(15);
    });
});
