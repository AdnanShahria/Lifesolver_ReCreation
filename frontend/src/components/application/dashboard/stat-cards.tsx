import { useTemplateCopy } from "@/components/foundations/template-copy/template-copy";
import { useState, type ComponentType } from "react";
import {
  RiArrowDownCircleFill,
  RiArrowUpCircleFill,
  RiIndeterminateCircleFill,
  RiInformationFill,
} from "@remixicon/react";
import { Focusable } from "react-aria-components";
import { Chip } from "@/components/base/badges/chip";
import { Tooltip, TooltipTrigger } from "@/components/base/tooltip/tooltip";
import { cx } from "@/utils/cx";

type IconComponent = ComponentType<{
  className?: string;
  "aria-hidden"?: boolean | "true" | "false";
}>;

export type StatCardsVariant = "plain" | "footer";
export type StatTone = "blue" | "orange" | "purple" | "pink" | "sky" | "emerald";

export type Stat = {
  id?: string;
  icon: IconComponent;
  label: string;
  value: string;
  delta: string;
  deltaColor: "lime" | "rose" | "neutral";
  tone?: StatTone;
  caption?: string;
  hint?: string;
  onClick?: () => void;
  isActive?: boolean;
};

const TILE_TONES: Record<StatTone, string> = {
  blue: "from-blue-500 to-blue-600",
  orange: "from-orange-400 to-orange-500",
  purple: "from-violet-500 to-indigo-600",
  pink: "from-pink-500 to-rose-600",
  sky: "from-sky-400 to-cyan-500",
  emerald: "from-emerald-500 to-teal-600",
};

const DELTA_STYLES: Record<
  Stat["deltaColor"],
  { icon: IconComponent; className: string; pill: string }
> = {
  lime: {
    icon: RiArrowUpCircleFill,
    className: "text-status-lime-text",
    pill: "bg-status-lime-background",
  },
  rose: {
    icon: RiArrowDownCircleFill,
    className: "text-status-rose-text",
    pill: "bg-status-rose-background",
  },
  neutral: {
    icon: RiIndeterminateCircleFill,
    className: "text-text-secondary",
    pill: "bg-background-secondary-default",
  },
};

function DeltaPill({ delta, deltaColor }: Pick<Stat, "delta" | "deltaColor">) {
  const localize = useTemplateCopy();
  const { icon: Icon, className, pill } = DELTA_STYLES[deltaColor];
  return localize((
    <span className={cx("flex shrink-0 items-center gap-1 rounded-full py-0.5 pe-2 ps-1", pill)}>
      <Icon className={cx("size-4 shrink-0", className)} aria-hidden />
      <span className={cx("text-body-medium whitespace-nowrap tabular-nums", className)}>
        {delta}
      </span>
    </span>
  ));
}

function StatHint({ label, hint }: { label: string; hint: string }) {
  const localize = useTemplateCopy();
  const [open, setOpen] = useState(false);
  return localize((
    <TooltipTrigger delay={200} isOpen={open} onOpenChange={setOpen}>
      <Focusable>
        <button
          type="button"
          aria-label={`About ${label}`}
          onClick={(e) => {
            e.stopPropagation();
            setOpen((isOpen) => !isOpen);
          }}
          className="flex shrink-0 cursor-pointer items-center justify-center rounded-full text-foreground-icon-secondary outline-none transition-colors duration-150 ease hover:text-foreground-icon-primary focus-visible:ring-2 focus-visible:ring-border-focus-ring"
        >
          <RiInformationFill className="size-4" aria-hidden />
        </button>
      </Focusable>
      <Tooltip size="md">{hint}</Tooltip>
    </TooltipTrigger>
  ));
}

function PlainStatCard({ stat }: { stat: Stat }) {
  const localize = useTemplateCopy();
  return localize((
    <section
      onClick={stat.onClick}
      className={cx(
        "flex min-h-32 min-w-0 flex-col items-start justify-between rounded-2xl border bg-background-secondary-default p-4 transition-all duration-200",
        stat.isActive
          ? "border-accent-500 ring-1 ring-accent-500/30 shadow-sm"
          : "border-border-button-default hover:border-border-button-hover",
        stat.onClick && "cursor-pointer hover:-translate-y-0.5 hover:shadow-sm",
      )}
    >
      <span className="flex items-center rounded-md bg-stat-card-icon-background p-1.5 shadow-2xs">
        <stat.icon className="size-5 shrink-0 text-foreground-icon-primary" aria-hidden />
      </span>
      <div className="flex w-full flex-col gap-0.5">
        <p className="w-full text-body-medium text-text-secondary">{stat.label}</p>
        <div className="flex w-full flex-wrap items-center gap-2">
          <p className="text-title-1-medium whitespace-nowrap text-text-primary tabular-nums">{stat.value}</p>
          <Chip variant="bold" color={stat.deltaColor}>
            {stat.delta}
          </Chip>
        </div>
      </div>
    </section>
  ));
}

function FooterStatCard({ stat }: { stat: Stat }) {
  const localize = useTemplateCopy();
  return localize((
    <section
      onClick={stat.onClick}
      className={cx(
        "flex min-w-0 flex-col rounded-2xl border bg-background-secondary-default p-2 transition-all duration-200",
        stat.isActive
          ? "border-accent-500 ring-1 ring-accent-500/30 shadow-sm"
          : "border-border-button-default hover:border-border-button-hover",
        stat.onClick && "cursor-pointer hover:-translate-y-0.5 hover:shadow-md",
      )}
    >
      <div className="flex w-full items-start justify-between gap-2.5 p-2">
        <span
          className={cx(
            "flex size-9 shrink-0 items-center justify-center rounded-2lg bg-linear-to-b shadow-xs",
            TILE_TONES[stat.tone ?? "blue"],
          )}
        >
          <stat.icon className="size-4 shrink-0 text-text-white" aria-hidden />
        </span>
        {stat.hint && <StatHint label={stat.label} hint={stat.hint} />}
      </div>

      <div className="flex flex-col gap-0.5 px-2 pt-1.5 pb-2.5">
        <p className="truncate text-body-2-medium text-text-secondary">{stat.label}</p>
        <p className="text-title-1-semibold whitespace-nowrap text-text-primary tabular-nums">
          {stat.value}
        </p>
      </div>

      <div className="mt-auto flex w-full items-center justify-between gap-2 rounded-2lg bg-background-inner-default py-1.5 pe-1.5 ps-2.5 shadow-card">
        <p className="truncate text-caption-1-medium text-text-secondary">
          {stat.caption ?? "Active filter"}
        </p>
        <DeltaPill delta={stat.delta} deltaColor={stat.deltaColor} />
      </div>
    </section>
  ));
}

export function StatCards({
  variant = "plain",
  stats = [],
  count,
  columns = 4,
  className,
}: {
  variant?: StatCardsVariant;
  stats?: Stat[];
  count?: number;
  columns?: 1 | 2 | 4;
  className?: string;
} = {}) {
  const localize = useTemplateCopy();
  return localize((
    <div
      className={cx(
        "grid w-full gap-3.5",
        columns === 1
          ? "grid-cols-1"
          : variant === "footer"
            ? "grid-cols-1 sm:grid-cols-2"
            : "grid-cols-2",
        columns === 4 && (variant === "footer" ? "xl:grid-cols-4" : "lg:grid-cols-4"),
        className,
      )}
    >
      {stats.slice(0, count ?? stats.length).map((stat) =>
        variant === "footer" ? (
          <FooterStatCard key={stat.id ?? stat.label} stat={stat} />
        ) : (
          <PlainStatCard key={stat.id ?? stat.label} stat={stat} />
        ),
      )}
    </div>
  ));
}
