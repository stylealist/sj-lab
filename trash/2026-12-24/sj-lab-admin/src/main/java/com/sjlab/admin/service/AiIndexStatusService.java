package com.sjlab.admin.service;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.cloud.client.ServiceInstance;
import org.springframework.cloud.client.discovery.DiscoveryClient;
import org.springframework.http.ResponseEntity;
import org.springframework.stereotype.Service;
import org.springframework.web.client.HttpStatusCodeException;
import org.springframework.web.client.RestClientException;
import org.springframework.web.client.RestTemplate;

/**
 * 임장 노트 "비슷한 단지" 의 AI 색인 상태를 수집 현황 줄로 만든다(2026-12-24).
 *
 * <p>색인은 fast-api-ai 가 하루 한 번 DB 를 읽어 서버 메모리에 만든다. 표가 아니라서 지금까지 관리자 화면 어디에도
 * 보이지 않았다 — 색인이 실패해 비슷한 단지가 비어도 알 길이 없었다. Eureka 로 {@code FAST-API-AI} 서버를 찾아
 * {@code /fast-api-ai/similar/status} 를 받아 종류마다 한 줄을 낸다. DB 는 쓰지 않는다.
 *
 * <p>수집 현황({@code /admin/batches})의 캐시 안에서 불린다. 따로 담아 두지 않는다.
 *
 * <p><b>단지 묻기</b>(2026-12-24, 지도에서 말로 단지 찾기)의 상태도 같은 서버에서 한 줄로 받는다
 * ({@code /fast-api-ai/ask/status}). 따로 만드는 색인이 없고(비슷한 단지 색인을 같이 쓴다) 질문이 올 때 계산하므로
 * "건수" 는 오늘 받은 질문 수다. 질문 내용은 그 응답에 없다(질문 수 · 평균 시간 · 모델을 올렸는지만 온다).
 */
@Service
public class AiIndexStatusService {

    static final String DOMAIN = "AI 분석";
    static final String SERVICE_ID = "FAST-API-AI";
    static final String STATUS_PATH = "/fast-api-ai/similar/status";
    static final String SOURCE = "fast-api-ai (매일 06:40 다시 만듦)";
    static final String ASK_PATH = "/fast-api-ai/ask/status";
    static final String ASK_SOURCE = "fast-api-ai (질문이 올 때 계산)";

    private final ObjectProvider<DiscoveryClient> discoveryClientProvider;
    private final RestTemplate restTemplate;

    public AiIndexStatusService(
            ObjectProvider<DiscoveryClient> discoveryClientProvider,
            @Qualifier("directRestTemplate") RestTemplate restTemplate) {
        this.discoveryClientProvider = discoveryClientProvider;
        this.restTemplate = restTemplate;
    }

    /** 수집 현황에 붙일 줄. 어떤 오류에도 한 줄 이상을 돌려준다(빈 목록이면 기능이 있는 줄도 모른다). */
    public List<Map<String, Object>> batchRows() {
        List<ServiceInstance> instances = instancesOf(discoveryClientProvider.getIfAvailable());
        if (instances.isEmpty()) {
            return List.of(unavailable("AI 서버가 Eureka 에 등록돼 있지 않습니다."));
        }
        String lastError = null;
        for (ServiceInstance instance : instances) {
            String baseUrl = instance.getUri().toString().replaceAll("/$", "");
            String url = baseUrl + STATUS_PATH;
            try {
                @SuppressWarnings("rawtypes")
                ResponseEntity<Map> res = restTemplate.getForEntity(url, Map.class);
                @SuppressWarnings("unchecked")
                Map<String, Object> body = res.getBody();
                if (body != null) {
                    List<Map<String, Object>> rows = toRows(body);
                    rows.add(askRowFrom(baseUrl));
                    return rows;
                }
                lastError = "빈 응답";
            } catch (HttpStatusCodeException e) {
                lastError = e.getStatusCode().value() == 404
                        ? "비슷한 단지 기능이 없는 판입니다(배포 전)."
                        : "HTTP " + e.getStatusCode().value();
            } catch (RestClientException e) {
                lastError = "AI 서버에 닿지 않습니다.";
            }
        }
        return List.of(unavailable(lastError));
    }

    /** 같은 AI 서버에서 단지 묻기 상태를 받아 한 줄로 만든다. 실패해도 줄은 낸다. */
    private Map<String, Object> askRowFrom(String baseUrl) {
        try {
            @SuppressWarnings("rawtypes")
            ResponseEntity<Map> res = restTemplate.getForEntity(baseUrl + ASK_PATH, Map.class);
            @SuppressWarnings("unchecked")
            Map<String, Object> body = res.getBody();
            return body == null ? askUnavailable("빈 응답") : askRow(body);
        } catch (HttpStatusCodeException e) {
            return askUnavailable(e.getStatusCode().value() == 404
                    ? "단지 묻기 기능이 없는 판입니다(배포 전)."
                    : "HTTP " + e.getStatusCode().value());
        } catch (RestClientException e) {
            return askUnavailable("AI 서버에 닿지 않습니다.");
        }
    }

    /** 단지 묻기 상태 응답을 줄로 바꾼다. 네트워크 없이 시험한다. */
    static Map<String, Object> askRow(Map<String, Object> body) {
        Map<String, Object> row = askBase();
        boolean ready = Boolean.TRUE.equals(body.get("ready"));
        long asked = body.get("questions_today") instanceof Number n ? n.longValue() : 0L;
        row.put("row_count", asked);
        row.put("last_updated_at", blankToNull(str(body.get("last_question_at"))));
        if (ready) {
            row.put("status", "OK");
            String avg = body.get("avg_ms_today") instanceof Number n ? String.format(Locale.ROOT, " · 평균 %.0fms", n.doubleValue()) : "";
            String model = Boolean.TRUE.equals(body.get("model_loaded")) ? "모델 올림" : "모델은 첫 질문 때 올림";
            row.put("note", "오늘 받은 질문 수" + avg + " · " + model + llmNote(body.get("llm")));
        } else {
            row.put("status", "ERROR");
            String reason = str(body.get("reason"));
            row.put("note", "쓸 수 없음" + (reason.isEmpty() ? "" : " (" + reason + ")"));
        }
        return row;
    }

    /**
     * 규칙이 못 읽은 말을 맡기는 작은 언어 모델(2026-12-24, Qwen3 1.7B)의 상태 한 마디. 꺼져 있어도 단지 묻기는
     * 규칙으로 답하므로 줄의 상태(OK)는 바꾸지 않고 글로만 알린다. 옛 판 AI 서버에는 {@code llm} 이 없다.
     */
    static String llmNote(Object llm) {
        if (!(llm instanceof Map<?, ?> m)) {
            return "";
        }
        if (Boolean.TRUE.equals(m.get("ready"))) {
            long used = m.get("used_today") instanceof Number n ? n.longValue() : 0L;
            return " · 언어 모델 준비(오늘 " + used + "번 읽음)";
        }
        String reason = str(m.get("reason"));
        if ("DISABLED".equals(reason)) {
            return " · 언어 모델 꺼둠";
        }
        return " · 언어 모델 없음" + (reason.isEmpty() ? "" : " (" + reason + ")");
    }

    private static Map<String, Object> askUnavailable(String note) {
        Map<String, Object> row = askBase();
        row.put("note", note == null ? "" : note);
        return row;
    }

    private static Map<String, Object> askBase() {
        Map<String, Object> row = base(ASK_PATH, "단지 묻기 · 문장 임베딩 · 언어 모델");
        row.put("source", ASK_SOURCE);
        return row;
    }

    /** 색인 상태 응답을 줄로 바꾼다. 네트워크 없이 시험한다. */
    @SuppressWarnings("unchecked")
    static List<Map<String, Object>> toRows(Map<String, Object> body) {
        Object types = body.get("types");
        List<Map<String, Object>> rows = new ArrayList<>();
        if (types instanceof List<?> list && !list.isEmpty()) {
            for (Object o : list) {
                if (o instanceof Map<?, ?> m) {
                    rows.add(typeRow((Map<String, Object>) m));
                }
            }
        } else {
            // 2026-12-24 오전 판은 아파트 하나만 맨 위에 담아 보냈다.
            rows.add(typeRow(body));
        }
        return rows;
    }

    private static Map<String, Object> typeRow(Map<String, Object> t) {
        String type = str(t.get("type"));
        if (type.isEmpty()) {
            type = str(t.get("property_type"));
        }
        if (type.isEmpty()) {
            type = "apt";
        }
        String label = str(t.get("label"));
        Map<String, Object> row = base(STATUS_PATH + " · " + type,
                "비슷한 단지 색인 · " + (label.isEmpty() ? type : label));
        boolean ready = Boolean.TRUE.equals(t.get("ready"));
        boolean building = Boolean.TRUE.equals(t.get("building"));
        long complexes = t.get("complexes") instanceof Number n ? n.longValue() : 0L;
        row.put("row_count", complexes);
        row.put("last_updated_at", blankToNull(str(t.get("built_at"))));
        if (ready) {
            row.put("status", complexes > 0 ? "OK" : "EMPTY");
            Object seconds = t.get("build_seconds");
            String took = seconds instanceof Number n ? String.format(Locale.ROOT, " · %.0f초 걸림", n.doubleValue()) : "";
            row.put("note", (building ? "다시 만드는 중 · " : "") + "견줄 수 있는 단지 수" + took);
        } else if (building) {
            row.put("status", "EMPTY");
            row.put("note", "색인을 만드는 중입니다");
        } else {
            row.put("status", "ERROR");
            String reason = str(t.get("reason"));
            row.put("note", "색인 없음" + (reason.isEmpty() ? "" : " (" + reason + ")"));
        }
        return row;
    }

    private static Map<String, Object> unavailable(String note) {
        Map<String, Object> row = base(STATUS_PATH, "비슷한 단지 색인");
        row.put("note", note == null ? "" : note);
        return row;
    }

    private static Map<String, Object> base(String tableName, String label) {
        Map<String, Object> row = new LinkedHashMap<>();
        row.put("domain", DOMAIN);
        row.put("table_name", tableName);
        row.put("label", label);
        row.put("source", SOURCE);
        row.put("estimated", false);
        row.put("row_count", 0L);
        row.put("last_updated_at", null);
        row.put("status", "UNAVAILABLE");
        row.put("note", "");
        return row;
    }

    private static List<ServiceInstance> instancesOf(DiscoveryClient discovery) {
        if (discovery == null) {
            return List.of();
        }
        try {
            for (String name : discovery.getServices()) {
                if (name != null && name.toUpperCase(Locale.ROOT).equals(SERVICE_ID)) {
                    List<ServiceInstance> list = discovery.getInstances(name);
                    return list == null ? List.of() : list;
                }
            }
        } catch (Exception ignored) {
            // Eureka 를 못 읽으면 등록 없음과 같다
        }
        return List.of();
    }

    private static String str(Object value) {
        return value == null ? "" : value.toString().trim();
    }

    private static String blankToNull(String value) {
        return value == null || value.isEmpty() ? null : value;
    }
}
