import React, { useEffect, useLayoutEffect, useRef, useState } from "react";
import useIsPhone from "../useIsPhone";

/**
 * 헤더 — 시설물 관리 · SJ 임장 노트와 같은 딥 네이비 그라데이션 + 접기 버튼 구조.
 * 로고 배지는 관리 그룹의 딥 인디고(#4f46e5 → #312e81)를 사용한다.
 */
function Header({ pages, activePage, onSelectPage, username, isAdmin, isTour, onLogout, hubUrl }) {
  const isPhone = useIsPhone();
  const [collapsed, setCollapsed] = useState(false);
  const [willCollapse, setWillCollapse] = useState(false);
  const contentInnerRef = useRef(null);
  const [contentHeight, setContentHeight] = useState(null);
  const [animating, setAnimating] = useState(false);

  const [isHubHovered, setIsHubHovered] = useState(false);
  const [isLogoutHovered, setIsLogoutHovered] = useState(false);
  const [isLogoHovered, setIsLogoHovered] = useState(false);
  const [hoveredPage, setHoveredPage] = useState(null);

  useLayoutEffect(() => {
    const el = contentInnerRef.current;
    if (!el) return undefined;
    const measure = () => setContentHeight(el.getBoundingClientRect().height);
    measure();
    if (typeof ResizeObserver !== "function") return undefined;
    const observer = new ResizeObserver(measure);
    observer.observe(el);
    return () => observer.disconnect();
  }, []);

  useEffect(() => {
    if (!animating) return undefined;
    const timer = window.setTimeout(() => setAnimating(false), 360);
    return () => window.clearTimeout(timer);
  }, [animating, collapsed]);

  const toggleCollapsed = () => {
    const next = !collapsed;
    setWillCollapse(next);
    setAnimating(true);
    setCollapsed(next);
  };

  const getPageStyle = (page) => {
    if (page.id === activePage) {
      return {
        ...tabBaseStyle,
        background: "rgba(165, 180, 252, 0.22)",
        color: "#ffffff",
        fontWeight: 600,
      };
    }
    return {
      ...tabBaseStyle,
      background: hoveredPage === page.id ? "rgba(148, 178, 232, 0.14)" : "transparent",
      color: hoveredPage === page.id ? "#ffffff" : "rgba(226, 232, 240, 0.76)",
    };
  };

  const featurePages = (pages || []).filter((page) => page.kind !== "info");
  const infoPages = (pages || []).filter((page) => page.kind === "info");

  const renderTab = (page) => (
    <button
      key={page.id}
      type="button"
      style={getPageStyle(page)}
      onClick={() => onSelectPage(page.id)}
      onMouseEnter={() => setHoveredPage(page.id)}
      onMouseLeave={() => setHoveredPage(null)}
      onFocus={() => setHoveredPage(page.id)}
      onBlur={() => setHoveredPage(null)}
      aria-current={page.id === activePage ? "page" : undefined}
    >
      {page.label}
    </button>
  );

  return (
    <header style={collapsed ? { ...headerStyle, ...headerCollapsedStyle } : headerStyle}>
      <div
        style={collapseShellStyle(collapsed, contentHeight, animating)}
        onTransitionEnd={(event) => {
          if (event.target === event.currentTarget && event.propertyName === "max-height") {
            setAnimating(false);
          }
        }}
      >
        <div
          ref={contentInnerRef}
          style={isPhone ? { ...contentStyle, ...contentPhoneStyle } : contentStyle}
        >
          <h1 style={logoHeadingStyle}>
            <button
              type="button"
              style={isLogoHovered ? { ...logoStyle, ...logoHoverStyle } : logoStyle}
              onClick={() => onSelectPage("overview")}
              onMouseEnter={() => setIsLogoHovered(true)}
              onMouseLeave={() => setIsLogoHovered(false)}
              onFocus={() => setIsLogoHovered(true)}
              onBlur={() => setIsLogoHovered(false)}
              title="관리자 페이지 종합 대시보드로 이동"
            >
              <span style={logoMarkStyle} aria-hidden="true">
                <svg width="20" height="20" viewBox="0 0 24 24" fill="none">
                  <path
                    d="M12 3l7.5 3v5.5c0 4.6-3.1 8.4-7.5 9.5-4.4-1.1-7.5-4.9-7.5-9.5V6L12 3z"
                    stroke="currentColor"
                    strokeWidth="1.8"
                    strokeLinejoin="round"
                  />
                  <path
                    d="M9 12.2l2.1 2.1 4.2-4.4"
                    stroke="#c7d2fe"
                    strokeWidth="1.9"
                    strokeLinecap="round"
                    strokeLinejoin="round"
                  />
                </svg>
              </span>
              <span style={logoTextStyle}>
                <span style={isPhone ? { ...logoTitleStyle, fontSize: "0.98rem" } : logoTitleStyle}>
                  SJ 관리자 페이지
                </span>
                {!isPhone && <span style={logoSubStyle}>Platform Operations Console</span>}
              </span>
            </button>
          </h1>

          <div style={isPhone ? { ...headerRightStyle, ...headerRightPhoneStyle } : headerRightStyle}>
            <div style={isPhone ? headerRightInnerPhoneStyle : headerRightInnerStyle}>
              <a
                href={hubUrl}
                title="sj-lab 허브로 이동"
                style={isHubHovered ? { ...hubLinkStyle, ...hubLinkHoverStyle } : hubLinkStyle}
                onMouseEnter={() => setIsHubHovered(true)}
                onMouseLeave={() => setIsHubHovered(false)}
                onFocus={() => setIsHubHovered(true)}
                onBlur={() => setIsHubHovered(false)}
              >
                <svg width="16" height="16" viewBox="0 0 24 24" fill="none" aria-hidden="true">
                  <path
                    d="M4 5h6v6H4zM14 5h6v6h-6zM4 13h6v6H4zM14 13h6v6h-6z"
                    stroke="currentColor"
                    strokeWidth="1.7"
                    strokeLinejoin="round"
                  />
                </svg>
                <span>허브</span>
              </a>

              {featurePages.length > 0 && (
                <nav style={navStyle} aria-label="관리 메뉴">
                  {featurePages.map(renderTab)}
                </nav>
              )}

              {infoPages.length > 0 && (
                <div style={dividedGroupStyle}>
                  <nav style={navStyle} aria-label="사이트 소개">
                    {infoPages.map(renderTab)}
                  </nav>
                </div>
              )}

              <div style={userBoxStyle}>
                {username && (
                  <span style={userNameStyle}>
                    <svg width="16" height="16" viewBox="0 0 24 24" fill="none" aria-hidden="true" style={userIconStyle}>
                      <circle cx="12" cy="8" r="4" stroke="currentColor" strokeWidth="1.8" />
                      <path
                        d="M4 20c1.5-3.5 4.5-5 8-5s6.5 1.5 8 5"
                        stroke="currentColor"
                        strokeWidth="1.8"
                        strokeLinecap="round"
                      />
                    </svg>
                    <strong style={userNameStrongStyle}>{username}</strong>님
                    {isAdmin && <span style={adminPillStyle}>관리자</span>}
                    {isTour && <span style={tourPillStyle}>일반계정</span>}
                  </span>
                )}
                <button
                  type="button"
                  style={isLogoutHovered ? { ...logoutButtonStyle, ...logoutButtonHoverStyle } : logoutButtonStyle}
                  onClick={onLogout}
                  onMouseEnter={() => setIsLogoutHovered(true)}
                  onMouseLeave={() => setIsLogoutHovered(false)}
                  onFocus={() => setIsLogoutHovered(true)}
                  onBlur={() => setIsLogoutHovered(false)}
                >
                  로그아웃
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>

      <button
        type="button"
        style={toggleButtonStyle}
        onClick={toggleCollapsed}
        aria-expanded={!collapsed}
        title={collapsed ? "헤더 펼치기" : "헤더 접기"}
      >
        <svg
          width="20"
          height="20"
          viewBox="0 0 20 20"
          fill="none"
          style={{
            color: "#ffffff",
            transform: willCollapse ? "rotate(180deg)" : "none",
            transition: "transform 0.3s ease",
          }}
        >
          <path d="M5 12L10 7L15 12" stroke="currentColor" strokeWidth="2" strokeLinecap="round" strokeLinejoin="round" />
        </svg>
      </button>
    </header>
  );
}

export default Header;

const headerStyle = {
  background: "linear-gradient(120deg, #0b1424 0%, #142440 55%, #1b3159 100%)",
  color: "#ffffff",
  boxShadow: "0 1px 0 rgba(255, 255, 255, 0.06), 0 6px 18px rgba(8, 15, 30, 0.28)",
  borderBottom: "1px solid rgba(255, 255, 255, 0.1)",
  position: "sticky",
  top: 0,
  zIndex: 1000,
  minHeight: "60px",
  transition: "min-height 0.3s cubic-bezier(0.4, 0, 0.2, 1)",
  boxSizing: "border-box",
  display: "flex",
  alignItems: "stretch",
  flexDirection: "column",
  justifyContent: "center",
  overflow: "visible",
};

const headerCollapsedStyle = { minHeight: "10px" };

const contentStyle = {
  padding: "0.8rem 2rem",
  display: "flex",
  justifyContent: "space-between",
  alignItems: "center",
  gap: "1rem",
  width: "100%",
  boxSizing: "border-box",
};

const contentPhoneStyle = {
  padding: "0.6rem 0.75rem",
  gap: "0.5rem",
  flexWrap: "wrap",
};

const collapseShellStyle = (collapsed, height, animating) => ({
  width: "100%",
  overflow: collapsed || animating ? "hidden" : "visible",
  maxHeight: collapsed ? "0px" : height == null ? "none" : height + "px",
  opacity: collapsed ? 0 : 1,
  pointerEvents: collapsed ? "none" : "auto",
  transition: "max-height 0.3s cubic-bezier(0.4, 0, 0.2, 1), opacity 0.25s ease",
});

const logoHeadingStyle = { flexShrink: 0, margin: 0, display: "flex" };

const logoStyle = {
  flexShrink: 0,
  display: "flex",
  alignItems: "center",
  gap: "0.65rem",
  margin: 0,
  padding: "0.2rem 0.35rem",
  marginLeft: "-0.35rem",
  border: "1px solid transparent",
  borderRadius: "12px",
  background: "transparent",
  color: "inherit",
  font: "inherit",
  textAlign: "left",
  cursor: "pointer",
  transition: "background 0.18s ease, border-color 0.18s ease",
};

const logoHoverStyle = {
  background: "rgba(165, 180, 252, 0.12)",
  border: "1px solid rgba(165, 180, 252, 0.28)",
};

const logoMarkStyle = {
  display: "flex",
  alignItems: "center",
  justifyContent: "center",
  width: "34px",
  height: "34px",
  borderRadius: "10px",
  color: "#ffffff",
  background: "linear-gradient(140deg, #4f46e5 0%, #312e81 100%)",
  boxShadow: "0 3px 10px rgba(79, 70, 229, 0.45)",
  flexShrink: 0,
};

const logoTextStyle = { display: "flex", flexDirection: "column", lineHeight: 1.15 };

const logoTitleStyle = { fontSize: "1.12rem", fontWeight: 600, letterSpacing: "-0.01em", color: "#f8fafc" };

const logoSubStyle = {
  fontSize: "0.66rem",
  fontWeight: 500,
  letterSpacing: "0.12em",
  textTransform: "uppercase",
  color: "rgba(226, 232, 240, 0.58)",
};

const headerRightStyle = {
  display: "flex",
  alignItems: "center",
  gap: "1rem",
  flexWrap: "wrap",
  justifyContent: "flex-end",
  minWidth: 0,
};

const headerRightPhoneStyle = {
  gap: "0.4rem",
  width: "100%",
  justifyContent: "flex-start",
  flexWrap: "nowrap",
  overflowX: "auto",
  scrollbarWidth: "none",
  msOverflowStyle: "none",
  WebkitMaskImage: "linear-gradient(to right, #000 calc(100% - 28px), transparent 100%)",
  maskImage: "linear-gradient(to right, #000 calc(100% - 28px), transparent 100%)",
  minWidth: 0,
};

const headerRightInnerStyle = {
  display: "flex",
  alignItems: "center",
  gap: "0.85rem",
  flexWrap: "wrap",
  justifyContent: "flex-end",
};

const headerRightInnerPhoneStyle = {
  display: "flex",
  alignItems: "center",
  gap: "0.45rem",
  flexShrink: 0,
  width: "max-content",
  paddingRight: "1.25rem",
};

const navStyle = {
  flexShrink: 0,
  display: "flex",
  gap: "0.15rem",
  background: "rgba(148, 178, 232, 0.1)",
  padding: "0.22rem",
  borderRadius: "12px",
  border: "1px solid rgba(148, 178, 232, 0.16)",
};

const groupDividerStyle = {
  paddingLeft: "0.9rem",
  borderLeft: "1px solid rgba(148, 178, 232, 0.2)",
};

const dividedGroupStyle = { display: "flex", alignItems: "center", ...groupDividerStyle };

const tabBaseStyle = {
  border: "none",
  padding: "0.4rem 0.9rem",
  borderRadius: "9px",
  cursor: "pointer",
  fontSize: "0.84rem",
  fontWeight: 500,
  whiteSpace: "nowrap",
  fontFamily: "inherit",
  transition: "background 0.18s ease, color 0.18s ease",
};

const userBoxStyle = {
  display: "flex",
  alignItems: "center",
  gap: "0.55rem",
  ...groupDividerStyle,
};

const userNameStyle = {
  display: "flex",
  alignItems: "center",
  gap: "0.35rem",
  fontSize: "0.82rem",
  color: "rgba(226, 232, 240, 0.76)",
  whiteSpace: "nowrap",
};

const userNameStrongStyle = {
  fontWeight: 600,
  color: "#f8fafc",
  maxWidth: "130px",
  overflow: "hidden",
  textOverflow: "ellipsis",
};

const adminPillStyle = {
  marginLeft: "0.2rem",
  padding: "0.12rem 0.45rem",
  borderRadius: "999px",
  background: "rgba(99, 102, 241, 0.26)",
  border: "1px solid rgba(165, 180, 252, 0.4)",
  color: "#c7d2fe",
  fontSize: "0.68rem",
  fontWeight: 600,
};

// 관리자가 아닌 로그인 계정 — 다른 네 사이트와 같은 "일반계정" 모양(2026-12-18 사용자 요청, 전에는 노란 "둘러보기").
const tourPillStyle = {
  ...adminPillStyle,
  // 회청색이 헤더 바탕에 묻혀 안 보였다(2026-12-18 사용자 지적) — 밝은 청록으로 바꿨다. 다섯 사이트 같은 값.
  background: "rgba(45, 212, 191, 0.24)",
  border: "1px solid rgba(94, 234, 212, 0.6)",
  color: "#ccfbf1",
};

const userIconStyle = { flexShrink: 0, color: "rgba(165, 180, 252, 0.92)" };

const hubLinkStyle = {
  display: "inline-flex",
  alignItems: "center",
  gap: "0.35rem",
  padding: "0.38rem 0.78rem",
  borderRadius: "999px",
  border: "1px solid rgba(148, 178, 232, 0.28)",
  color: "rgba(226, 232, 240, 0.85)",
  fontSize: "0.78rem",
  fontWeight: 500,
  textDecoration: "none",
  whiteSpace: "nowrap",
  transition: "background 0.18s ease, color 0.18s ease, border-color 0.18s ease",
};

const hubLinkHoverStyle = {
  background: "rgba(255, 255, 255, 0.1)",
  border: "1px solid rgba(148, 178, 232, 0.5)",
  color: "#ffffff",
};

const logoutButtonStyle = {
  padding: "0.38rem 0.88rem",
  borderRadius: "999px",
  border: "1px solid rgba(255, 255, 255, 0.2)",
  background: "rgba(255, 255, 255, 0.08)",
  color: "rgba(226, 232, 240, 0.88)",
  fontSize: "0.78rem",
  fontWeight: 500,
  cursor: "pointer",
  whiteSpace: "nowrap",
  fontFamily: "inherit",
  transition: "background 0.18s ease, color 0.18s ease",
};

const logoutButtonHoverStyle = { background: "rgba(255, 255, 255, 0.16)", color: "#ffffff" };

const toggleButtonStyle = {
  position: "absolute",
  bottom: "-12px",
  left: "50%",
  transform: "translateX(-50%)",
  background: "linear-gradient(135deg, rgb(30, 41, 59), rgb(51, 65, 85))",
  border: "2px solid rgba(255, 255, 255, 0.2)",
  borderRadius: "50%",
  width: "32px",
  height: "32px",
  display: "flex",
  alignItems: "center",
  justifyContent: "center",
  cursor: "pointer",
  zIndex: 1001,
  boxShadow: "0 4px 12px rgba(0, 0, 0, 0.3)",
  padding: 0,
};
