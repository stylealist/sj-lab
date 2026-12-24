package com.sjlab.admin.service;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.Test;

class AiIndexStatusServiceTest {

    @Test
    void eachTypeBecomesOneRow() {
        Map<String, Object> body = Map.of("types", List.of(
                Map.of("type", "apt", "label", "아파트", "ready", true, "building", false,
                        "complexes", 27827, "built_at", "2026-12-24 11:03:48", "build_seconds", 111.7),
                Map.of("type", "rh", "label", "연립 · 다세대", "ready", false, "building", true, "complexes", 0),
                Map.of("type", "offi", "label", "오피스텔", "ready", false, "building", false,
                        "reason", "NOT_CONFIGURED", "complexes", 0)));
        List<Map<String, Object>> rows = AiIndexStatusService.toRows(body);
        assertEquals(3, rows.size());
        assertEquals("AI 분석", rows.get(0).get("domain"));
        assertEquals("OK", rows.get(0).get("status"));
        assertEquals(27827L, rows.get(0).get("row_count"));
        assertEquals("2026-12-24 11:03:48", rows.get(0).get("last_updated_at"));
        assertEquals("EMPTY", rows.get(1).get("status"));
        assertEquals("ERROR", rows.get(2).get("status"));
        assertTrue(String.valueOf(rows.get(2).get("note")).contains("NOT_CONFIGURED"));
        // 줄 키가 겹치면 화면 목록이 한 줄로 합쳐진다
        assertTrue(!rows.get(0).get("table_name").equals(rows.get(1).get("table_name")));
    }

    @Test
    void complexAskStatusBecomesOneRow() {
        Map<String, Object> ok = AiIndexStatusService.askRow(Map.of(
                "ready", true, "reason", "READY", "model_loaded", true,
                "questions_today", 6, "avg_ms_today", 32, "last_question_at", "2026-12-24 15:14:40"));
        assertEquals("AI 분석", ok.get("domain"));
        assertEquals("OK", ok.get("status"));
        assertEquals(6L, ok.get("row_count"));
        assertEquals("2026-12-24 15:14:40", ok.get("last_updated_at"));
        assertTrue(String.valueOf(ok.get("note")).contains("평균 32ms"));

        Map<String, Object> missing = AiIndexStatusService.askRow(Map.of("ready", false, "reason", "MODEL_MISSING"));
        assertEquals("ERROR", missing.get("status"));
        assertTrue(String.valueOf(missing.get("note")).contains("MODEL_MISSING"));
        // 비슷한 단지 줄과 키가 겹치지 않아야 한다
        assertTrue(!ok.get("table_name").equals(AiIndexStatusService.STATUS_PATH));
        // 옛 판 AI 서버(llm 없음)는 언어 모델 말을 붙이지 않는다
        assertTrue(!String.valueOf(ok.get("note")).contains("언어 모델"));
    }

    @Test
    void complexAskRowTellsLanguageModelState() {
        Map<String, Object> ready = AiIndexStatusService.askRow(Map.of(
                "ready", true, "reason", "READY", "questions_today", 3,
                "llm", Map.of("ready", true, "reason", "READY", "used_today", 2)));
        assertEquals("OK", ready.get("status"));
        assertTrue(String.valueOf(ready.get("note")).contains("언어 모델 준비(오늘 2번 읽음)"));

        Map<String, Object> missing = AiIndexStatusService.askRow(Map.of(
                "ready", true, "reason", "READY", "questions_today", 0,
                "llm", Map.of("ready", false, "reason", "BINARY_MISSING")));
        assertEquals("OK", missing.get("status"));   // 규칙으로는 답하므로 줄은 정상이다
        assertTrue(String.valueOf(missing.get("note")).contains("언어 모델 없음 (BINARY_MISSING)"));
        assertTrue(AiIndexStatusService.llmNote(Map.of("ready", false, "reason", "DISABLED")).contains("꺼둠"));
    }

    @Test
    void oldSingleTypeResponseStillWorks() {
        List<Map<String, Object>> rows = AiIndexStatusService.toRows(
                Map.of("ready", true, "complexes", 100, "label", "아파트"));
        assertEquals(1, rows.size());
        assertEquals("OK", rows.get(0).get("status"));
    }
}
