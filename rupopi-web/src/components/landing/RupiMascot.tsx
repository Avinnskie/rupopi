import React from "react";

export type RupiMood = "calm" | "happy" | "worried" | "shy";

interface RupiMascotProps extends React.SVGProps<SVGSVGElement> {
  mood?: RupiMood;
  title?: string;
}

export const RUPI_SMILE: Record<RupiMood, string> = {
  calm: "M79.6 125.1C85.2 129.1 90.9 129.1 96.7 125.1",
  happy: "M77.6 123.6C83.8 131.4 92.4 131.4 98.7 123.6",
  worried: "M79.6 129.4C85.2 125.6 90.9 125.6 96.7 129.4",
  shy: "M81.6 125.6C85.8 128.4 90.4 128.4 94.7 125.6",
};

const STAR =
  "M0 -12.6C1 -5.4 4.7 -1.2 11.1 0C4.7 0.9 1 4.7 0 11.3C-1.1 4.8 -4.8 1 -11.1 0C-4.8 -1.2 -1.1 -5.4 0 -12.6Z";

function Eye({ cx, side, mood }: { cx: number; side: "l" | "r"; mood: RupiMood }) {
  if (mood === "shy") {
    return (
      <path
        className={`rupi-lid rupi-lid-${side}`}
        d={`M${cx - 14} 112C${cx - 8} 120.5 ${cx + 8} 120.5 ${cx + 14} 112`}
        stroke="#29222E"
        strokeWidth="3.4"
        strokeLinecap="round"
      />
    );
  }
  return (
    <g className={`rupi-eye rupi-eye-${side}`}>
      <circle cx={cx} cy="112.5" r="17.1" fill="#FBF2E2" />
      <g className={`rupi-pupil rupi-pupil-${side}`}>
        <circle className="rupi-iris" cx={cx} cy="112.9" r="12.6" fill="#29222E" />
        <g transform={`translate(${cx} 112.5)`}>
          <path
            className="rupi-star"
            d={STAR}
            fill="#FBF2E2"
            opacity={mood === "happy" ? 1 : 0}
          />
        </g>
      </g>
      <ellipse className="rupi-cheek" cx={cx} cy="135.8" rx="18.5" ry="15.2" fill="#FFC546" />
    </g>
  );
}

/** Rupi, maskot Rupopi. Digambar dari vektor asli di `assets/rive/source`. */
export const RupiMascot = React.forwardRef<SVGSVGElement, RupiMascotProps>(
  function RupiMascot({ mood = "calm", title, ...rest }, ref) {
    return (
      <svg
        ref={ref}
        viewBox="0 0 176 154"
        fill="none"
        xmlns="http://www.w3.org/2000/svg"
        role={title ? "img" : undefined}
        aria-label={title}
        aria-hidden={title ? undefined : true}
        overflow="visible"
        {...rest}
      >
        <g className="rupi-ear rupi-ear-l">
          <path
            d="M40.2 53.8C33 27.1 30.3 13.6 32 13.2C33.8 13 44.5 8.8 64 0.5C65.9 -0.2 66.9 0.7 67 3C70.6 29.6 76 46 83.2 52.3L40.2 53.8Z"
            fill="#41CAFA"
          />
          <circle cx="55.4" cy="31.8" r="11.9" fill="#AAE8FF" />
        </g>
        <g className="rupi-ear rupi-ear-r">
          <path
            d="M135.5 53.8C142.7 27.1 145.4 13.6 143.7 13.2C141.9 13 131.2 8.8 111.7 0.5C109.8 -0.2 108.8 0.7 108.7 3C105.1 29.6 99.7 46 92.5 52.3L135.5 53.8Z"
            fill="#41CAFA"
          />
          <circle cx="120.3" cy="31.7" r="11.9" fill="#AAE8FF" />
        </g>
        <g className="rupi-body">
          <path
            d="M35.59 49.71C70.53 51.01 105.47 50.91 140.41 49.41C156.43 49.31 166.59 56.26 170.89 70.28C176.9 93.86 178.25 127.95 171.19 134.85C150.77 157.53 25.23 160.23 4.81 134.7C-2.7 125.54 -0.45 91.15 5.41 69.83C9.91 56.91 19.97 50.21 35.59 49.71Z"
            fill="#FFC546"
          />
          <path
            className="rupi-seam"
            d="M6.16 66.08L88 92.66L169.24 65.92"
            stroke="#FBF2E2"
            strokeWidth="3.9"
          />
          <path
            className="rupi-clasp"
            d="M82.59 81.99C86.2 81.59 89.8 81.59 93.41 81.99L95.66 97.91C90.55 98.71 85.5 98.71 80.49 97.91L82.59 81.99Z"
            fill="#FBF2E2"
          />
        </g>
        <g className="rupi-face">
          <Eye cx={56.6} side="l" mood={mood} />
          <Eye cx={119.5} side="r" mood={mood} />
          <path
            className="rupi-smile"
            d={RUPI_SMILE[mood]}
            stroke="#29222E"
            strokeWidth="1.8"
            strokeLinecap="round"
          />
        </g>
      </svg>
    );
  }
);
