package com.omninest.modules.weather.service;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.Ed25519Signer;
import com.nimbusds.jose.jwk.Curve;
import com.nimbusds.jose.jwk.OctetKeyPair;
import com.nimbusds.jose.util.Base64URL;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import com.omninest.common.config.ConfigValueProvider;
import com.omninest.common.enums.ErrorCode;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.SafeUrlValidator;
import com.omninest.modules.weather.dto.WeatherDto;
import com.sun.net.httpserver.HttpServer;
import java.io.IOException;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.security.KeyFactory;
import java.security.PrivateKey;
import java.security.spec.PKCS8EncodedKeySpec;
import java.util.Base64;
import java.util.Date;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Nested;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.http.HttpMethod;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.web.client.RestTemplate;
import tools.jackson.databind.JsonNode;

/**
 * 验证天气聚合、位置解析和 JWT 签名行为。
 *
 * @author OmniNest
 */
@ExtendWith(MockitoExtension.class)
class WeatherServiceTest {

    @Mock
    private ConfigValueProvider configValueProvider;
    @Mock
    private WeatherCacheStore weatherCacheStore;
    @Mock
    private RestTemplate restTemplate;
    @Mock
    private SafeUrlValidator safeUrlValidator;

    private WeatherService weatherService;

    @BeforeEach
    void setUp() {
        weatherService = new WeatherService(configValueProvider, weatherCacheStore, safeUrlValidator);
        ReflectionTestUtils.setField(weatherService, "restTemplate", restTemplate);
    }

    @Test
    @DisplayName("出站地址：元数据服务基址在请求前被拒绝")
    void apiUriRejectsMetadataBaseUrl() {
        assertThatThrownBy(() -> ReflectionTestUtils.invokeMethod(
                weatherService, "apiUri", "http://169.254.169.254", "/weather/v1/current/39.92/116.41"))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("元数据服务");
    }

    @Test
    @DisplayName("出站地址：管理员配置的内网代理仍可请求并剥离末尾斜杠")
    void apiUriKeepsConfiguredProxyOrigin() {
        URI uri = ReflectionTestUtils.invokeMethod(
                weatherService, "apiUri", "http://weather-proxy.lan:8080/", "/weather/v1/current/39.92/116.41?lang=zh");

        assertThat(uri).isEqualTo(
                URI.create("http://weather-proxy.lan:8080/weather/v1/current/39.92/116.41?lang=zh"));
    }

    @Test
    @DisplayName("出站地址：基址解析到受限地址段时拒绝")
    void apiUriRejectsOriginResolvingToRestrictedSegment() {
        doThrow(new BusinessException(ErrorCode.BAD_REQUEST, "URL 不能指向本地或内网地址"))
                .when(safeUrlValidator)
                .requireSelfHostedSafeHost(any(URI.class));

        assertThatThrownBy(() -> ReflectionTestUtils.invokeMethod(
                weatherService, "apiUri", "http://weather-cache.internal", "/weather/v1/current/39.92/116.41"))
                .isInstanceOf(BusinessException.class)
                .hasMessageContaining("内网地址");
    }

    @Test
    @DisplayName("HTTP GET 不跟随跳转：Bearer JWT 不会随 3xx 送出")
    void httpGetDoesNotFollowRedirects() throws IOException {
        AtomicReference<String> leakedPath = new AtomicReference<>("");
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        int port = server.getAddress().getPort();
        server.createContext("/now", exchange -> {
            exchange.getResponseHeaders().set("Location", "http://127.0.0.1:" + port + "/leak");
            exchange.sendResponseHeaders(302, -1);
            exchange.close();
        });
        server.createContext("/leak", exchange -> {
            leakedPath.set(exchange.getRequestURI().getPath());
            byte[] body = "{\"code\":\"200\"}".getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().set("Content-Type", "application/json");
            exchange.sendResponseHeaders(200, body.length);
            try (OutputStream responseBody = exchange.getResponseBody()) {
                responseBody.write(body);
            }
        });
        server.start();
        try {
            WeatherService localService = new WeatherService(configValueProvider, weatherCacheStore, safeUrlValidator);

            JsonNode result = ReflectionTestUtils.invokeMethod(
                    localService, "httpGet", URI.create("http://127.0.0.1:" + port + "/now"), "jwt");

            assertThat(result).isNull();
            assertThat(leakedPath.get()).isEmpty();
        } finally {
            server.stop(0);
        }
    }

    private Map<String, String> baseConfigs() {
        return Map.of(
            "weather.enabled", "true",
            "weather.qweather.url", "https://abc.def.qweatherapi.com",
            "weather.location", "116.41,39.92",
            "weather.qweather.project", "test-project",
            "weather.qweather.credential", "test-cred",
            "weather.qweather.key", generateTestEd25519Key()
        );
    }

    private void stubConfigs(Map<String, String> values) {
        when(configValueProvider.findByKey(anyString())).thenAnswer(invocation ->
            Optional.ofNullable(values.get(invocation.getArgument(0)))
        );
    }

    private void stubJwtCache() {
        when(weatherCacheStore.findJwt(anyString())).thenReturn(Optional.empty());
        when(weatherCacheStore.findWeather(anyString())).thenReturn(Optional.empty());
    }

    /**
     * 根据 URI 路径返回不同响应
     */
    private void stubRestTemplateWithResponses(Map<String, String> pathToResponse) {
        when(restTemplate.execute(
            any(URI.class),
            any(HttpMethod.class),
            any(),
            any()
        )).thenAnswer(invocation -> {
            URI uri = invocation.getArgument(0);
            String uriStr = uri.toString();
            for (var entry : pathToResponse.entrySet()) {
                if (uriStr.contains(entry.getKey())) {
                    return entry.getValue().getBytes(StandardCharsets.UTF_8);
                }
            }
            return "{}".getBytes(StandardCharsets.UTF_8);
        });
    }

    /** 空气质量 v1 响应（经纬度输入，直接调用 airquality） */
    private static final String AIR_QUALITY_V1_RESPONSE = """
        {
          "indexes":[
            {"code":"us-epa","name":"AQI (US)","aqi":46,"aqiDisplay":"46","level":"1","category":"Good"}
          ],
          "pollutants":[
            {"code":"pm2p5","name":"PM 2.5","concentration":{"value":11.0,"unit":"μg/m3"}}
          ]
        }
        """;

    /** GeoAPI 响应（LocationID 查询） */
    private static final String GEO_API_RESPONSE = """
        {
          "code":"200",
          "location":[
            {
              "id":"101260501",
              "name":"贵阳",
              "lat":"26.65",
              "lon":"106.71",
              "adm2":"贵阳",
              "adm1":"贵州",
              "country":"中国"
            }
          ]
        }
        """;

    @Nested
    @DisplayName("服务未启用时")
    class WhenDisabled {

        @Test
        @DisplayName("返回空天气数据")
        void returnsEmptyWeather() {
            stubConfigs(Map.of("weather.enabled", "false"));

            WeatherDto result = weatherService.getRealtimeWeather(null);

            assertThat(result.text()).isEmpty();
            assertThat(result.temp()).isZero();
        }

        @Test
        @DisplayName("配置读取中断时不缓存部分结果")
        void doesNotCachePartialConfiguration() {
            when(configValueProvider.findByKey(anyString())).thenAnswer(invocation -> {
                String key = invocation.getArgument(0);
                if ("weather.enabled".equals(key)) {
                    return Optional.of("true");
                }
                throw new IllegalStateException("config unavailable");
            });

            WeatherDto result = weatherService.getRealtimeWeather(null);

            assertThat(result.text()).isEmpty();
            // 读取失败时返回默认配置供本次请求使用，但不写入缓存；下一次请求会重试。
            assertThat(ReflectionTestUtils.getField(weatherService, "configCache")).isNull();
        }

        @Test
        @DisplayName("未配置专属 API Host 时直接降级且不回退已停服域名")
        void degradesWhenApiHostMissing() {
            stubConfigs(Map.of(
                    "weather.enabled", "true",
                    "weather.location", "116.41,39.92",
                    "weather.qweather.project", "test-project",
                    "weather.qweather.credential", "test-cred",
                    "weather.qweather.key", generateTestEd25519Key()
            ));

            WeatherDto result = weatherService.getRealtimeWeather("116.41,39.92");

            assertThat(result.status()).isEqualTo(WeatherDto.STATUS_UPSTREAM_ERROR);
            verify(restTemplate, never()).execute(any(URI.class), any(HttpMethod.class), any(), any());
        }

        @Test
        @DisplayName("保留配置中心的 API 地址和默认位置")
        void keepsConfiguredEndpointAndLocation() {
            Map<String, String> configs = Map.of(
                    "weather.enabled", "false",
                    "weather.qweather.base-url", "https://weather.example/api",
                    "weather.location", "31.23,121.47"
            );
            stubConfigs(configs);

            weatherService.getRealtimeWeather(null);

            assertThat(ReflectionTestUtils.getField(weatherService, "configCache"))
                    .isEqualTo(Map.of(
                            "weather.enabled", "false",
                            "weather.qweather.url", "https://weather.example/api",
                            "weather.location", "31.23,121.47"
                    ));
        }
    }

    @Nested
    @DisplayName("聚合天气数据时（经纬度输入，Weather API v1）")
    class AggregationWithLatLon {

        @Test
        @DisplayName("正确聚合实时天气 + 空气质量 + 预报，并完成 v1 单位与格式换算")
        void aggregatesAllThreeApis() {
            stubConfigs(baseConfigs());
            stubJwtCache();

            Map<String, String> responses = new HashMap<>();
            responses.put("/weather/v1/current/", """
                {
                  "validTime":"2025-06-01T12:00+08:00",
                  "condition":{"text":"晴","code":"100"},
                  "temperature":{"value":28.4,"unit":"°C"},
                  "feelsLike":{"value":29.6,"unit":"°C"},
                  "humidity":0.45,
                  "wind":{
                    "direction":{"degree":226,"compass":"sw"},
                    "speed":{"value":4.74,"unit":"m/s"},
                    "scale":3
                  },
                  "precipitation":{"amount":{"value":0.5,"unit":"mm"},"type":"rain"},
                  "pressure":{"value":1012.6,"unit":"hPa"},
                  "visibility":{"value":25000,"unit":"m"},
                  "uvIndex":7
                }
                """);
            responses.put("/airquality/v1/current/", AIR_QUALITY_V1_RESPONSE);
            responses.put("/weather/v1/daily/", """
                {
                  "days":[
                    {
                      "forecastStartTime":"2025-06-01T00:00+08:00",
                      "forecastEndTime":"2025-06-02T00:00+08:00",
                      "astro":{
                        "sunrise":"2025-06-01T04:50+08:00",
                        "sunset":"2025-06-01T19:30+08:00"
                      },
                      "temperatureMax":{"value":29.94,"unit":"°C"},
                      "temperatureMin":{"value":21.6,"unit":"°C"},
                      "uvIndexMax":8,
                      "daytime":{
                        "forecastStartTime":"2025-06-01T07:00+08:00",
                        "condition":{"text":"晴","code":"100"}
                      },
                      "nighttime":{
                        "forecastStartTime":"2025-06-01T19:00+08:00",
                        "condition":{"text":"晴","code":"100"}
                      }
                    },
                    {
                      "forecastStartTime":"2025-06-02T00:00+08:00",
                      "forecastEndTime":"2025-06-03T00:00+08:00",
                      "astro":{
                        "sunrise":"2025-06-02T04:49+08:00",
                        "sunset":"2025-06-02T19:31+08:00"
                      },
                      "temperatureMax":{"value":29.1,"unit":"°C"},
                      "temperatureMin":{"value":20.8,"unit":"°C"},
                      "uvIndexMax":6,
                      "daytime":{
                        "forecastStartTime":"2025-06-02T07:00+08:00",
                        "condition":{"text":"多云","code":"101"}
                      },
                      "nighttime":{
                        "forecastStartTime":"2025-06-02T19:00+08:00",
                        "condition":{"text":"多云","code":"101"}
                      }
                    }
                  ]
                }
                """);
            responses.put("/weather/v1/hourly/", """
                {
                  "hours":[
                    {
                      "forecastTime":"2025-06-01T13:00+08:00",
                      "condition":{"text":"晴","code":"100"},
                      "temperature":{"value":28.2,"unit":"°C"}
                    },
                    {
                      "forecastTime":"2025-06-01T22:00+08:00",
                      "condition":{"text":"晴","code":"100"},
                      "temperature":{"value":23.7,"unit":"°C"}
                    }
                  ]
                }
                """);
            stubRestTemplateWithResponses(responses);

            WeatherDto result = weatherService.getRealtimeWeather("116.41,39.92");

            assertThat(result.temp()).isEqualTo(28.0);
            assertThat(result.feelsLike()).isEqualTo(30.0);
            assertThat(result.text()).isEqualTo("晴");
            assertThat(result.icon()).isEqualTo("100");
            assertThat(result.humidity()).isEqualTo("45%");
            assertThat(result.windSpeed()).isEqualTo("17 km/h");
            assertThat(result.windDir()).isEqualTo("西南风");
            assertThat(result.windScale()).isEqualTo("3");
            assertThat(result.pressure()).isEqualTo("1013 hPa");
            assertThat(result.visibility()).isEqualTo("25 km");
            assertThat(result.precip()).isEqualTo("0.5 mm");
            assertThat(result.aqi()).isEqualTo(46);
            assertThat(result.aqiCategory()).isEqualTo("Good");
            assertThat(result.pm2p5()).isEqualTo(11);
            assertThat(result.sunrise()).isEqualTo("04:50");
            assertThat(result.sunset()).isEqualTo("19:30");
            assertThat(result.uvIndex()).isEqualTo(7);
            assertThat(result.tempMax()).isEqualTo(30.0);
            assertThat(result.tempMin()).isEqualTo(22.0);
            assertThat(result.hourly()).hasSize(2);
            assertThat(result.hourly().get(0).time()).isEqualTo("2025-06-01T13:00+08:00");
            assertThat(result.hourly().get(0).temp()).isEqualTo(28);
            assertThat(result.hourly().get(0).icon()).isEqualTo("100");
            // 夜间小时（22:00 晚于日落 19:30）将晴 100 映射为晴夜 150，保留前端月相图标。
            assertThat(result.hourly().get(1).temp()).isEqualTo(24);
            assertThat(result.hourly().get(1).icon()).isEqualTo("150");
            assertThat(result.daily()).hasSize(2);
            assertThat(result.daily().get(0).date()).isEqualTo("2025-06-01");
            assertThat(result.daily().get(0).tempMax()).isEqualTo(30);
            assertThat(result.daily().get(0).tempMin()).isEqualTo(22);
            assertThat(result.daily().get(0).iconDay()).isEqualTo("100");
            assertThat(result.daily().get(0).iconNight()).isEqualTo("150");
            assertThat(result.daily().get(0).textDay()).isEqualTo("晴");
            assertThat(result.daily().get(1).iconNight()).isEqualTo("151");
        }

        @Test
        @DisplayName("空气质量请求失败时仍返回天气数据，且实况缺 uvIndex 时回退当日 uvIndexMax")
        void returnsWeatherWhenAirFails() {
            stubConfigs(baseConfigs());
            stubJwtCache();

            Map<String, String> responses = new HashMap<>();
            responses.put("/weather/v1/current/", """
                {
                  "validTime":"2025-06-01T21:00+08:00",
                  "condition":{"text":"多云","code":"101"},
                  "temperature":{"value":25.0,"unit":"°C"},
                  "feelsLike":{"value":26.0,"unit":"°C"},
                  "humidity":0.60,
                  "wind":{
                    "direction":{"degree":90,"compass":"e"},
                    "speed":{"value":2.2,"unit":"m/s"},
                    "scale":2
                  },
                  "pressure":{"value":1010.0,"unit":"hPa"},
                  "visibility":{"value":1500,"unit":"m"}
                }
                """);
            responses.put("/weather/v1/daily/", """
                {
                  "days":[
                    {
                      "forecastStartTime":"2025-06-01T00:00+08:00",
                      "astro":{"sunrise":"2025-06-01T04:50+08:00","sunset":"2025-06-01T19:30+08:00"},
                      "temperatureMax":{"value":28.0,"unit":"°C"},
                      "temperatureMin":{"value":20.0,"unit":"°C"},
                      "uvIndexMax":5,
                      "daytime":{"condition":{"text":"多云","code":"101"}},
                      "nighttime":{"condition":{"text":"阴","code":"104"}}
                    }
                  ]
                }
                """);
            responses.put("/weather/v1/hourly/", """
                {
                  "hours":[
                    {"forecastTime":"2025-06-01T13:00+08:00","temperature":{"value":25.0},"condition":{"code":"101","text":"多云"}}
                  ]
                }
                """);
            stubRestTemplateWithResponses(responses);

            WeatherDto result = weatherService.getRealtimeWeather("116.41,39.92");

            assertThat(result.temp()).isEqualTo(25.0);
            assertThat(result.icon()).isEqualTo("151");
            assertThat(result.visibility()).isEqualTo("1.5 km");
            assertThat(result.uvIndex()).isEqualTo(5);
            assertThat(result.daily().get(0).iconNight()).isEqualTo("104");
            // 空气质量接口缺失时必须是 null：0 会被读成"空气优"。
            assertThat(result.aqi()).isNull();
            assertThat(result.pm2p5()).isNull();
            assertThat(result.aqiCategory()).isEqualTo("--");
        }

        @Test
        @DisplayName("实时天气返回 v1 error 对象时返回空数据")
        void returnsEmptyWhenWeatherNowFails() {
            stubConfigs(baseConfigs());
            stubJwtCache();

            Map<String, String> responses = new HashMap<>();
            responses.put("/weather/v1/current/", """
                {
                  "error":{
                    "status":403,
                    "title":"Invalid Host",
                    "detail":"Invalid API host"
                  }
                }
                """);
            stubRestTemplateWithResponses(responses);

            WeatherDto result = weatherService.getRealtimeWeather("116.41,39.92");

            assertThat(result.text()).isEmpty();
            assertThat(result.status()).isEqualTo(WeatherDto.STATUS_UPSTREAM_ERROR);
        }
    }

    @Nested
    @DisplayName("LocationID 输入（需要 GeoAPI 转换）")
    class LocationIdInput {

        @Test
        @DisplayName("GeoAPI 明确返回城市不存在才写负缓存")
        void geoNotFoundMarksLocationMissing() {
            Map<String, String> configs = new HashMap<>(baseConfigs());
            configs.put("weather.location", "不存在市");
            stubConfigs(configs);
            when(weatherCacheStore.findJwt(anyString())).thenReturn(Optional.empty());
            Map<String, String> responses = new HashMap<>();
            responses.put("/geo/v2/city/lookup", "{\"code\":\"404\"}");
            stubRestTemplateWithResponses(responses);

            WeatherDto result = weatherService.getRealtimeWeather(null);

            assertThat(result.text()).isEmpty();
            verify(weatherCacheStore).markLocationMissing("不存在市");
        }

        @Test
        @DisplayName("坐标反查 404 的负缓存键与读取键一致（含语言后缀）")
        void geoNotFoundForCoordinatesMarksSameLocalizedKey() {
            stubConfigs(baseConfigs());
            stubJwtCache();
            Map<String, String> responses = new HashMap<>();
            responses.put("/geo/v2/city/lookup", "{\"code\":\"404\"}");
            stubRestTemplateWithResponses(responses);

            WeatherDto result = weatherService.getRealtimeWeather("116.41,39.92");

            assertThat(result.text()).isEmpty();
            // 读取侧使用 cityName + "|" + lang；写入漏掉语言后缀会让负缓存永远不命中。
            verify(weatherCacheStore).markLocationMissing("116.41,39.92|zh");
        }

        @Test
        @DisplayName("GeoAPI 网络异常不得把城市误标为不存在")
        void geoTransportFailureDoesNotMarkLocationMissing() {
            stubConfigs(baseConfigs());
            stubJwtCache();
            when(restTemplate.execute(
                    any(URI.class),
                    any(HttpMethod.class),
                    any(),
                    any()
            )).thenThrow(new RuntimeException("network down"));

            WeatherDto result = weatherService.getRealtimeWeather("贵阳");

            assertThat(result.text()).isEmpty();
            verify(weatherCacheStore, never()).markLocationMissing(anyString());
        }

        @Test
        @DisplayName("GPS 坐标使用 GeoAPI 反查的城市名作为展示地区")
        void gpsCoordinatesUseReverseGeocodedName() {
            stubConfigs(baseConfigs());
            stubJwtCache();
            Map<String, String> responses = new HashMap<>();
            responses.put("/geo/v2/city/lookup", GEO_API_RESPONSE);
            responses.put("/weather/v1/current/", """
                {
                  "validTime":"2025-06-01T12:00+08:00",
                  "condition":{"text":"多云","code":"101"},
                  "temperature":{"value":22.0,"unit":"°C"},
                  "feelsLike":{"value":22.0,"unit":"°C"}
                }
                """);
            stubRestTemplateWithResponses(responses);

            WeatherDto result = weatherService.getRealtimeWeather("116.41,39.92");

            assertThat(result.locationName()).isEqualTo("贵阳");
            // 反查名按语言隔离缓存，避免首个语言用户的名称串给其他语言。
            verify(weatherCacheStore).saveLocation(eq("116.41,39.92|zh"), any());
        }

        @Test
        @DisplayName("LocationID 通过 GeoAPI 转换为经纬度后调用 Weather v1 与空气质量 API")
        void locationIdConvertedViaGeoApi() {
            Map<String, String> configs = new HashMap<>(baseConfigs());
            configs.put("weather.location", "贵阳");
            stubConfigs(configs);
            stubJwtCache();

            Map<String, String> responses = new HashMap<>();
            responses.put("/geo/v2/city/lookup", GEO_API_RESPONSE);
            responses.put("/weather/v1/current/26.65/106.71", """
                {
                  "validTime":"2025-06-01T12:00+08:00",
                  "condition":{"text":"多云","code":"101"},
                  "temperature":{"value":22.0,"unit":"°C"},
                  "feelsLike":{"value":22.0,"unit":"°C"},
                  "humidity":0.65,
                  "wind":{
                    "direction":{"degree":90,"compass":"e"},
                    "speed":{"value":1.7,"unit":"m/s"},
                    "scale":2
                  },
                  "pressure":{"value":1012.0,"unit":"hPa"},
                  "visibility":{"value":15000,"unit":"m"}
                }
                """);
            responses.put("/weather/v1/daily/26.65/106.71", """
                {
                  "days":[
                    {
                      "forecastStartTime":"2025-06-01T00:00+08:00",
                      "astro":{"sunrise":"2025-06-01T06:00+08:00","sunset":"2025-06-01T19:30+08:00"},
                      "temperatureMax":{"value":25.0,"unit":"°C"},
                      "temperatureMin":{"value":18.0,"unit":"°C"},
                      "uvIndexMax":5
                    }
                  ]
                }
                """);
            responses.put("/airquality/v1/current/26.65/106.71", AIR_QUALITY_V1_RESPONSE);
            stubRestTemplateWithResponses(responses);

            WeatherDto result = weatherService.getRealtimeWeather("101260501");

            assertThat(result.temp()).isEqualTo(22.0);
            assertThat(result.aqi()).isEqualTo(46);
            assertThat(result.pm2p5()).isEqualTo(11);
        }
    }

    @Nested
    @DisplayName("WeatherDto.empty()")
    class EmptyDto {

        @Test
        @DisplayName("返回安全的默认值")
        void returnsSafeDefaults() {
            WeatherDto empty = WeatherDto.empty();

            assertThat(empty.temp()).isZero();
            assertThat(empty.text()).isEmpty();
            assertThat(empty.icon()).isEqualTo("999");
            assertThat(empty.humidity()).isEqualTo("--");
            assertThat(empty.sunrise()).isEqualTo("--");
            assertThat(empty.aqiCategory()).isEqualTo("--");
        }
    }

    @Nested
    @DisplayName("JWT 生成")
    class JwtGeneration {

        @Test
        @DisplayName("Ed25519 测试密钥可正常解析和签名")
        void testKeyCanBeUsedForSigning() throws Exception {
            String pem = generateTestEd25519Key();
            String base64 = pem
                    .replace("-----BEGIN PRIVATE KEY-----", "")
                    .replace("-----END PRIVATE KEY-----", "")
                    .replaceAll("\\s", "");
            byte[] pkcs8Bytes = Base64.getDecoder().decode(base64);

            PKCS8EncodedKeySpec keySpec = new PKCS8EncodedKeySpec(pkcs8Bytes);
            KeyFactory kf = KeyFactory.getInstance("Ed25519");
            PrivateKey privateKey = kf.generatePrivate(keySpec);

            assertThat(privateKey).isNotNull();
            assertThat(privateKey.getEncoded()).isNotNull();

            byte[] rawKey = new byte[32];
            byte[] encoded = privateKey.getEncoded();
            System.arraycopy(encoded, encoded.length - 32, rawKey, 0, 32);
            Base64URL d = Base64URL.encode(rawKey);
            Base64URL x = Base64URL.encode(new byte[32]);
            OctetKeyPair okp = new OctetKeyPair.Builder(
                    Curve.Ed25519, x).d(d).build();

            JWSHeader header = new JWSHeader.Builder(
                    JWSAlgorithm.EdDSA).keyID("test-cred").build();
            JWTClaimsSet claims = new JWTClaimsSet.Builder()
                    .subject("test-project")
                    .issueTime(new Date())
                    .expirationTime(new Date(System.currentTimeMillis() + 3600000))
                    .build();
            SignedJWT jwt = new SignedJWT(header, claims);
            jwt.sign(new Ed25519Signer(okp));

            String token = jwt.serialize();
            assertThat(token).isNotEmpty();
            assertThat(token.split("\\.")).hasSize(3);
        }

        @Test
        @DisplayName("端到端：配置加载 + JWT 生成 + Weather v1 API 调用")
        void endToEndWeatherFetch() {
            stubConfigs(baseConfigs());
            stubJwtCache();

            Map<String, String> responses = new HashMap<>();
            responses.put("/weather/v1/current/", """
                    {
                      "validTime":"2025-06-01T12:00+08:00",
                      "condition":{"text":"晴","code":"100"},
                      "temperature":{"value":10.0,"unit":"°C"},
                      "feelsLike":{"value":10.0,"unit":"°C"},
                      "humidity":0.50,
                      "wind":{
                        "direction":{"degree":0,"compass":"n"},
                        "speed":{"value":1.4,"unit":"m/s"},
                        "scale":1
                      },
                      "pressure":{"value":1013.0,"unit":"hPa"},
                      "visibility":{"value":10000,"unit":"m"}
                    }
                    """);
            responses.put("/airquality/v1/current/", AIR_QUALITY_V1_RESPONSE);
            responses.put("/weather/v1/daily/", "{\"days\":[]}");
            stubRestTemplateWithResponses(responses);

            WeatherDto result = weatherService.getRealtimeWeather("116.41,39.92");

            assertThat(result.temp()).isEqualTo(10.0);
            assertThat(result.aqi()).isEqualTo(46);
        }
    }

    @Nested
    @DisplayName("按界面语言请求与缓存")
    class LanguageAndCacheKey {

        private static final String CURRENT_RESPONSE = """
            {
              "validTime":"2025-06-01T12:00+08:00",
              "condition":{"text":"Clear","code":"100"},
              "temperature":{"value":28.0,"unit":"°C"},
              "feelsLike":{"value":30.0,"unit":"°C"},
              "humidity":0.45,
              "wind":{
                "direction":{"degree":225,"compass":"sw"},
                "speed":{"value":3.3,"unit":"m/s"},
                "scale":2
              },
              "pressure":{"value":1013.0,"unit":"hPa"},
              "visibility":{"value":25000,"unit":"m"}
            }
            """;

        /** 以指定语言发起一次聚合查询，返回全部出站 URI。 */
        private List<String> requestedUris(String lang) {
            stubConfigs(baseConfigs());
            stubJwtCache();
            Map<String, String> responses = new HashMap<>();
            responses.put("/weather/v1/current/", CURRENT_RESPONSE);
            // 7 日预报完整才写缓存：缓存键用例必须提供非空 days 才能命中保存分支。
            responses.put("/weather/v1/daily/",
                    "{\"days\":[{\"forecastStartTime\":\"2025-06-01T00:00+08:00\"}]}");
            stubRestTemplateWithResponses(responses);

            weatherService.getRealtimeWeather("116.41,39.92", null, lang);

            ArgumentCaptor<URI> captor = ArgumentCaptor.forClass(URI.class);
            verify(restTemplate, times(5))
                    .execute(captor.capture(), any(HttpMethod.class), any(), any());
            return captor.getAllValues().stream().map(URI::toString).toList();
        }

        @Test
        @DisplayName("带文案的五个调用都带上请求语言，且天气 v1 接口携带经纬度与 localTime=true")
        void passesLangOnEveryTextBearingCall() {
            List<String> uris = requestedUris("en");

            assertThat(uris).hasSize(5);
            assertThat(uris).allSatisfy(uri -> assertThat(uri).endsWith("lang=en"));
            assertThat(uris).anyMatch(uri -> uri.contains("/geo/v2/city/lookup"));
            assertThat(uris).anyMatch(uri -> uri.contains("/weather/v1/current/39.92/116.41?localTime=true&lang=en"));
            assertThat(uris).anyMatch(uri -> uri.contains("/weather/v1/daily/39.92/116.41?days=7&localTime=true&lang=en"));
            assertThat(uris).anyMatch(uri -> uri.contains("/weather/v1/hourly/39.92/116.41?hours=24&localTime=true&lang=en"));
            assertThat(uris).anyMatch(uri -> uri.contains("/airquality/v1/current/39.92/116.41?lang=en"));
        }

        @Test
        @DisplayName("英文界面下风向方位代码格式化为英文缩写")
        void formatsWindDirectionInEnglish() {
            stubConfigs(baseConfigs());
            stubJwtCache();
            Map<String, String> responses = new HashMap<>();
            responses.put("/weather/v1/current/", CURRENT_RESPONSE);
            stubRestTemplateWithResponses(responses);

            WeatherDto result = weatherService.getRealtimeWeather("116.41,39.92", null, "en");

            assertThat(result.windDir()).isEqualTo("SW");
        }

        @Test
        @DisplayName("缓存键带语言，避免中文文案被英文用户复用")
        void keysWeatherCacheByLanguage() {
            requestedUris("en");

            verify(weatherCacheStore).findWeather("116.41,39.92:en");
            verify(weatherCacheStore).saveWeather(eq("116.41,39.92:en"), any(WeatherDto.class));
        }

        @Test
        @DisplayName("白名单外的语言码回落到中文，不原样拼进入站 URL")
        void fallsBackOutsideWhitelist() {
            assertThat(WeatherService.normalizeLang(null)).isEqualTo("zh");
            assertThat(WeatherService.normalizeLang("zh-Hans")).isEqualTo("zh");
            assertThat(WeatherService.normalizeLang("EN-us")).isEqualTo("en");
            assertThat(WeatherService.normalizeLang("ru")).isEqualTo("zh");
            assertThat(WeatherService.normalizeLang("en&lang=zh")).isEqualTo("zh");

            assertThat(requestedUris("en&lang=zh"))
                    .allSatisfy(uri -> assertThat(uri).endsWith("lang=zh"));
        }
    }

    private String generateTestEd25519Key() {
        byte[] pkcs8 = new byte[48];
        pkcs8[0] = 0x30; pkcs8[1] = 0x2e;
        pkcs8[2] = 0x02; pkcs8[3] = 0x01; pkcs8[4] = 0x00;
        pkcs8[5] = 0x30; pkcs8[6] = 0x05;
        pkcs8[7] = 0x06; pkcs8[8] = 0x03; pkcs8[9] = 0x2b; pkcs8[10] = 0x65; pkcs8[11] = 0x70;
        pkcs8[12] = 0x04; pkcs8[13] = 0x22;
        pkcs8[14] = 0x04; pkcs8[15] = 0x20;
        for (int i = 16; i < 48; i++) {
            pkcs8[i] = (byte) (i - 15);
        }
        Base64.Encoder encoder = Base64.getEncoder();
        String base64 = encoder.encodeToString(pkcs8);
        return "-----BEGIN PRIVATE KEY-----\n" + base64 + "\n-----END PRIVATE KEY-----";
    }
}
