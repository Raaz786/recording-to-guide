import React from "react";
import { AbsoluteFill } from "remotion";

// The screens of "Harbor", a made-up client-reporting tool. Everything here is invented:
// it exists only so the demo recording shows no real person's data.

const C = {
  bg: "#F4F6F8",
  surface: "#FFFFFF",
  line: "#E1E6EC",
  text: "#16202B",
  soft: "#5A6675",
  brand: "#0F766E",
  brandSoft: "#D9F0EC",
  side: "#0E2A2B",
};

const card: React.CSSProperties = {
  background: C.surface,
  border: `1px solid ${C.line}`,
  borderRadius: 16,
};

const Shell: React.FC<{ active: string; children: React.ReactNode }> = ({ active, children }) => (
  <AbsoluteFill style={{ background: C.bg, color: C.text, flexDirection: "row", fontSize: 26 }}>
    <div style={{ width: 300, background: C.side, color: "#DCE7E6", padding: "40px 28px", display: "flex", flexDirection: "column", gap: 44 }}>
      <div style={{ display: "flex", alignItems: "center", gap: 14, fontSize: 32, fontWeight: 600, color: "#FFFFFF" }}>
        <div style={{ width: 40, height: 40, borderRadius: 10, background: "#2DD4BF" }} />
        Harbor
      </div>
      <div style={{ display: "flex", flexDirection: "column", gap: 8 }}>
        {["Clients", "Reports", "Billing", "Settings"].map((item) => (
          <div
            key={item}
            style={{
              padding: "14px 18px",
              borderRadius: 10,
              background: item === active ? "rgba(255,255,255,0.12)" : "transparent",
              color: item === active ? "#FFFFFF" : "#A9BDBB",
              fontWeight: item === active ? 600 : 400,
            }}
          >
            {item}
          </div>
        ))}
      </div>
    </div>
    <div style={{ flex: 1, padding: "64px 72px", display: "flex", flexDirection: "column", gap: 36, position: "relative" }}>{children}</div>
  </AbsoluteFill>
);

const Title: React.FC<{ crumb?: string; children: React.ReactNode; action?: string }> = ({ crumb, children, action }) => (
  <div style={{ display: "flex", alignItems: "flex-end", justifyContent: "space-between" }}>
    <div>
      {crumb ? <div style={{ color: C.soft, fontSize: 24, marginBottom: 10 }}>{crumb}</div> : null}
      <div style={{ fontSize: 60, fontWeight: 600, letterSpacing: -1 }}>{children}</div>
    </div>
    {action ? (
      <div style={{ background: C.brand, color: "#FFFFFF", fontWeight: 600, padding: "18px 30px", borderRadius: 12 }}>{action}</div>
    ) : null}
  </div>
);

const Tabs: React.FC<{ active: string }> = ({ active }) => (
  <div style={{ display: "flex", gap: 44, borderBottom: `2px solid ${C.line}` }}>
    {["Overview", "Reports", "Notes"].map((tab) => (
      <div
        key={tab}
        style={{
          padding: "0 4px 18px",
          marginBottom: -2,
          fontWeight: tab === active ? 600 : 400,
          color: tab === active ? C.brand : C.soft,
          borderBottom: `4px solid ${tab === active ? C.brand : "transparent"}`,
        }}
      >
        {tab}
      </div>
    ))}
  </div>
);

const clients = [
  ["Blue Kettle Cafe", "Growth", "October 2026"],
  ["Northside Dental", "Starter", "October 2026"],
  ["Marlow & Finch Studio", "Growth", "September 2026"],
  ["Tidewater Yoga", "Starter", "October 2026"],
  ["Copper Lane Books", "Growth", "October 2026"],
];

export const ClientsScreen: React.FC = () => (
  <Shell active="Clients">
    <Title>Clients</Title>
    <div style={{ ...card, overflow: "hidden" }}>
      <div style={{ display: "flex", padding: "20px 32px", color: C.soft, fontSize: 22, borderBottom: `1px solid ${C.line}` }}>
        <div style={{ flex: 2 }}>Client</div>
        <div style={{ flex: 1 }}>Plan</div>
        <div style={{ flex: 1 }}>Last report</div>
      </div>
      {clients.map(([name, plan, last], index) => (
        <div
          key={name}
          style={{
            display: "flex",
            alignItems: "center",
            padding: "30px 32px",
            borderBottom: index < clients.length - 1 ? `1px solid ${C.line}` : "none",
            background: index === 0 ? "#F0FAF8" : "transparent",
          }}
        >
          <div style={{ flex: 2, fontWeight: 600 }}>{name}</div>
          <div style={{ flex: 1, color: C.soft }}>{plan}</div>
          <div style={{ flex: 1, color: C.soft }}>{last}</div>
        </div>
      ))}
    </div>
  </Shell>
);

const Stat: React.FC<{ label: string; value: string }> = ({ label, value }) => (
  <div style={{ ...card, flex: 1, padding: "28px 32px" }}>
    <div style={{ color: C.soft, fontSize: 22 }}>{label}</div>
    <div style={{ fontSize: 52, fontWeight: 600, marginTop: 8 }}>{value}</div>
  </div>
);

const Bars: React.FC<{ heights: number[] }> = ({ heights }) => (
  <div style={{ ...card, padding: 32, display: "flex", alignItems: "flex-end", gap: 22, height: 360 }}>
    {heights.map((height, index) => (
      <div key={index} style={{ flex: 1, height: `${height}%`, borderRadius: 8, background: index === heights.length - 1 ? C.brand : C.brandSoft }} />
    ))}
  </div>
);

export const OverviewScreen: React.FC = () => (
  <Shell active="Clients">
    <Title crumb="Clients / Blue Kettle Cafe">Blue Kettle Cafe</Title>
    <Tabs active="Overview" />
    <div style={{ display: "flex", gap: 28 }}>
      <Stat label="Website visits" value="4,812" />
      <Stat label="Leads" value="96" />
      <Stat label="Ad spend" value="$1,240" />
    </div>
    <Bars heights={[38, 52, 47, 61, 58, 72, 80]} />
  </Shell>
);

const pastReports = ["October 2026", "September 2026", "August 2026", "July 2026"];

const ReportsBody: React.FC = () => (
  <>
    <Title crumb="Clients / Blue Kettle Cafe" action="New report">
      Blue Kettle Cafe
    </Title>
    <Tabs active="Reports" />
    <div style={{ ...card, overflow: "hidden" }}>
      {pastReports.map((month, index) => (
        <div
          key={month}
          style={{
            display: "flex",
            alignItems: "center",
            justifyContent: "space-between",
            padding: "30px 32px",
            borderBottom: index < pastReports.length - 1 ? `1px solid ${C.line}` : "none",
          }}
        >
          <div style={{ fontWeight: 600 }}>{month} report</div>
          <div style={{ background: C.brandSoft, color: C.brand, fontWeight: 600, fontSize: 22, padding: "8px 18px", borderRadius: 999 }}>Sent</div>
        </div>
      ))}
    </div>
  </>
);

export const ReportsScreen: React.FC = () => (
  <Shell active="Clients">
    <ReportsBody />
  </Shell>
);

export const NewReportScreen: React.FC = () => (
  <Shell active="Clients">
    <ReportsBody />
    <AbsoluteFill style={{ background: "rgba(14, 42, 43, 0.55)", alignItems: "center", justifyContent: "center" }}>
      <div style={{ ...card, width: 820, padding: 48, display: "flex", flexDirection: "column", gap: 32, boxShadow: "0 30px 80px rgba(0,0,0,0.3)" }}>
        <div style={{ fontSize: 44, fontWeight: 600 }}>New report</div>
        <div style={{ display: "flex", flexDirection: "column", gap: 12 }}>
          <div style={{ color: C.soft, fontSize: 22 }}>Month</div>
          <div style={{ border: `2px solid ${C.brand}`, borderRadius: 12, padding: "20px 24px", display: "flex", justifyContent: "space-between" }}>
            <span>November 2026</span>
            <span style={{ color: C.soft }}>▾</span>
          </div>
        </div>
        <div style={{ display: "flex", alignItems: "center", gap: 16 }}>
          <div style={{ width: 32, height: 32, borderRadius: 8, background: C.brand, color: "#FFFFFF", display: "flex", alignItems: "center", justifyContent: "center", fontSize: 22 }}>✓</div>
          Include ad spend
        </div>
        <div style={{ display: "flex", justifyContent: "flex-end", gap: 16 }}>
          <div style={{ padding: "18px 30px", borderRadius: 12, border: `1px solid ${C.line}`, fontWeight: 600 }}>Cancel</div>
          <div style={{ padding: "18px 30px", borderRadius: 12, background: C.brand, color: "#FFFFFF", fontWeight: 600 }}>Create</div>
        </div>
      </div>
    </AbsoluteFill>
  </Shell>
);

export const PreviewScreen: React.FC = () => (
  <Shell active="Clients">
    <Title crumb="Clients / Blue Kettle Cafe / Reports" action="Send to client">
      November 2026 report
    </Title>
    <div style={{ display: "flex", gap: 28 }}>
      <Stat label="Website visits" value="5,104" />
      <Stat label="Leads" value="112" />
      <Stat label="Ad spend" value="$1,310" />
      <Stat label="Cost per lead" value="$11.70" />
    </div>
    <Bars heights={[44, 50, 63, 58, 70, 77, 91]} />
  </Shell>
);

export const SentScreen: React.FC = () => (
  <Shell active="Clients">
    <div style={{ flex: 1, display: "flex", flexDirection: "column", alignItems: "center", justifyContent: "center", gap: 28, textAlign: "center" }}>
      <div style={{ width: 150, height: 150, borderRadius: 75, background: C.brand, color: "#FFFFFF", fontSize: 84, display: "flex", alignItems: "center", justifyContent: "center" }}>✓</div>
      <div style={{ fontSize: 68, fontWeight: 600, letterSpacing: -1 }}>Report sent</div>
      <div style={{ color: C.soft, fontSize: 30, maxWidth: 900 }}>Blue Kettle Cafe will get the November 2026 report by email.</div>
    </div>
  </Shell>
);
