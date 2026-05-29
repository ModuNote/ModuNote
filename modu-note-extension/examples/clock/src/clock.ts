/** Current clock display values rendered by the widget. */
export type ClockSnapshot = {
  readonly isoTime: string;
  readonly timeText: string;
  readonly dateText: string;
  readonly tickText: string;
  readonly statusText: string;
};

/** Options used to format one clock snapshot. */
export type ClockSnapshotOptions = {
  readonly locale?: string;
  readonly timeZone?: string;
  readonly tickCount: number;
};

/** Options used by the clock controller. */
export type ClockControllerOptions = {
  readonly intervalMs?: number;
  readonly locale?: string;
  readonly timeZone?: string;
  readonly now?: () => Date;
};

/** Writable text target used by the clock renderer. */
export type ClockTextTarget = {
  textContent: string | null;
};

/** Writable time target used by the clock renderer. */
export type ClockTimeTarget = ClockTextTarget & {
  setAttribute(name: string, value: string): void;
};

/** DOM target set required by the clock widget. */
export type ClockDom = {
  readonly time: ClockTimeTarget;
  readonly date: ClockTextTarget;
  readonly tick: ClockTextTarget;
  readonly status: ClockTextTarget;
};

/** Running clock controller for tests and the widget bootstrap. */
export type ClockController = {
  start(): void;
  stop(): void;
  tickNow(): ClockSnapshot;
};

/**
 * Creates a formatted snapshot for one instant.
 *
 * @param now Instant used for the visible clock values.
 * @param options Locale, timezone, and tick counter inputs.
 * @returns Formatted clock display values.
 */
export function createClockSnapshot(
  now: Date,
  options: ClockSnapshotOptions
): ClockSnapshot {
  const formatterLocale: string | undefined = options.locale;
  const timeZoneOption: Pick<Intl.DateTimeFormatOptions, "timeZone"> =
    options.timeZone === undefined ? {} : { timeZone: options.timeZone };
  const timeText: string = new Intl.DateTimeFormat(formatterLocale, {
    ...timeZoneOption,
    hour: "2-digit",
    minute: "2-digit",
    second: "2-digit",
    hour12: false
  }).format(now);
  const dateText: string = new Intl.DateTimeFormat(formatterLocale, {
    ...timeZoneOption,
    weekday: "short",
    year: "numeric",
    month: "short",
    day: "2-digit"
  }).format(now);

  return {
    isoTime: now.toISOString(),
    timeText,
    dateText,
    tickText: `Tick ${options.tickCount}`,
    statusText: "JavaScript timer is running"
  };
}

/**
 * Writes one snapshot into the clock widget DOM.
 *
 * @param dom Clock widget DOM targets.
 * @param snapshot Display values to render.
 */
export function renderClockSnapshot(dom: ClockDom, snapshot: ClockSnapshot): void {
  dom.time.textContent = snapshot.timeText;
  dom.time.setAttribute("datetime", snapshot.isoTime);
  dom.date.textContent = snapshot.dateText;
  dom.tick.textContent = snapshot.tickText;
  dom.status.textContent = snapshot.statusText;
}

/**
 * Creates a start/stop controller for the live clock timer.
 *
 * @param dom Clock widget DOM targets.
 * @param options Optional interval, locale, timezone, and clock source.
 * @returns Controller used to run and stop the timer.
 */
export function createClockController(
  dom: ClockDom,
  options: ClockControllerOptions = {}
): ClockController {
  const intervalMs: number = options.intervalMs ?? 1000;
  const now: () => Date = options.now ?? (() => new Date());
  let tickCount: number = 0;
  let timerId: ReturnType<typeof setInterval> | null = null;

  const tickNow = (): ClockSnapshot => {
    tickCount += 1;
    const snapshotOptions: ClockSnapshotOptions = {
      ...(options.locale === undefined ? {} : { locale: options.locale }),
      ...(options.timeZone === undefined ? {} : { timeZone: options.timeZone }),
      tickCount
    };
    const snapshot: ClockSnapshot = createClockSnapshot(now(), snapshotOptions);
    renderClockSnapshot(dom, snapshot);
    return snapshot;
  };

  return {
    start(): void {
      if (timerId !== null) {
        return;
      }
      tickNow();
      timerId = setInterval(tickNow, intervalMs);
    },
    stop(): void {
      if (timerId === null) {
        return;
      }
      clearInterval(timerId);
      timerId = null;
    },
    tickNow
  };
}
