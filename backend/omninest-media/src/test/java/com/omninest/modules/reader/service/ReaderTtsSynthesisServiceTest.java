package com.omninest.modules.reader.service;

import static org.junit.jupiter.api.Assertions.assertArrayEquals;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyDouble;
import static org.mockito.ArgumentMatchers.anyInt;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omninest.common.ai.SpeechSynthesisGateway;
import com.omninest.common.ai.SpeechSynthesisGateway.SynthesizedSpeech;
import com.omninest.common.error.BusinessException;
import com.omninest.common.security.SafeUrlValidator;
import com.omninest.modules.reader.dto.ReaderTtsDtos.ReaderTtsConfigStatusDto;
import com.omninest.modules.reader.dto.ReaderTtsDtos.ReaderTtsSynthesizeRequest;
import com.omninest.modules.reader.dto.ReaderTtsDtos.ReaderTtsTestRequest;
import com.omninest.modules.reader.service.ReaderTtsSynthesisService.SynthesizedAudio;
import java.io.ByteArrayInputStream;
import java.io.InputStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpHeaders;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.util.List;
import java.util.Map;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;

class ReaderTtsSynthesisServiceTest {

    private ReaderRuntimeConfigService configService;
    private SafeUrlValidator safeUrlValidator;
    private SpeechSynthesisGateway speechSynthesisGateway;
    private HttpClient httpClient;
    private ReaderTtsSynthesisService service;

    @BeforeEach
    void setUp() {
        configService = mock(ReaderRuntimeConfigService.class);
        when(configService.ttsProvider()).thenReturn("system");
        when(configService.ttsSidecarEnabled()).thenReturn(false);
        when(configService.ttsSidecarEndpoint()).thenReturn("http://127.0.0.1:8090");
        when(configService.ttsSidecarSecretConfigured()).thenReturn(true);
        when(configService.ttsSidecarVoice()).thenReturn("zf_xiaoxiao");
        when(configService.ttsAzureEnabled()).thenReturn(false);
        when(configService.ttsAzureRegion()).thenReturn(ReaderRuntimeConfigService.DEFAULT_TTS_AZURE_REGION);
        when(configService.ttsAzureApiKey()).thenReturn("");
        when(configService.ttsAzureVoice()).thenReturn(ReaderRuntimeConfigService.DEFAULT_TTS_AZURE_VOICE);
        when(configService.ttsOpenAiEnabled()).thenReturn(false);
        when(configService.ttsOpenAiBaseUrl()).thenReturn("");
        when(configService.ttsOpenAiApiKey()).thenReturn("");
        when(configService.ttsOpenAiModel()).thenReturn(ReaderRuntimeConfigService.DEFAULT_TTS_OPENAI_MODEL);
        when(configService.ttsOpenAiVoice()).thenReturn(ReaderRuntimeConfigService.DEFAULT_TTS_OPENAI_VOICE);
        safeUrlValidator = mock(SafeUrlValidator.class);
        speechSynthesisGateway = mock(SpeechSynthesisGateway.class);
        httpClient = mock(HttpClient.class);
        service = new ReaderTtsSynthesisService(configService, safeUrlValidator, speechSynthesisGateway, httpClient);
    }

    @Test
    void resolveSpeechEndpointNormalizesRootV1AndFullPath() {
        assertEquals(
                URI.create("http://127.0.0.1:8880/v1/audio/speech"),
                ReaderTtsSynthesisService.resolveSpeechEndpoint("http://127.0.0.1:8880/")
        );
        assertEquals(
                URI.create("http://127.0.0.1:8880/v1/audio/speech"),
                ReaderTtsSynthesisService.resolveSpeechEndpoint("http://127.0.0.1:8880/v1")
        );
        assertEquals(
                URI.create("http://127.0.0.1:8880/v1/audio/speech"),
                ReaderTtsSynthesisService.resolveSpeechEndpoint("http://127.0.0.1:8880/v1/audio/speech")
        );
    }

    @Test
    void rejectsMetadataEndpointForSsrfProtection() {
        when(configService.ttsProvider()).thenReturn("openai");
        when(configService.ttsOpenAiEnabled()).thenReturn(true);
        when(configService.ttsOpenAiBaseUrl()).thenReturn("http://169.254.169.254");
        assertThrows(
                BusinessException.class,
                () -> service.synthesize(new ReaderTtsSynthesizeRequest("测试句", 1.0, null))
        );
    }

    @Test
    void returnsSystemStatusWhenDisabledAndRejectsSynthesis() {
        ReaderTtsConfigStatusDto status = service.getClientStatus();
        assertFalse(status.neuralEnabled());
        assertEquals("system", status.provider());
        assertTrue(status.voices().isEmpty());
        assertThrows(
                BusinessException.class,
                () -> service.synthesize(new ReaderTtsSynthesizeRequest("测试句", 1.0, null))
        );
    }

    @Test
    void synthesizesViaLocalAiSidecarAndExposesCuratedKokoroVoices() {
        when(configService.ttsProvider()).thenReturn("sidecar");
        when(configService.ttsSidecarEnabled()).thenReturn(true);
        byte[] wavBytes = new byte[96];
        wavBytes[0] = 'R';
        wavBytes[1] = 'I';
        wavBytes[2] = 'F';
        wavBytes[3] = 'F';
        wavBytes[8] = 'W';
        wavBytes[9] = 'A';
        wavBytes[10] = 'V';
        wavBytes[11] = 'E';
        when(speechSynthesisGateway.synthesizeSpeech(anyString(), anyString(), anyDouble(), anyString(), anyInt()))
                .thenReturn(new SynthesizedSpeech(wavBytes, "audio/wav"));

        ReaderTtsConfigStatusDto status = service.getClientStatus();
        assertTrue(status.neuralEnabled());
        assertEquals("sidecar", status.provider());
        assertEquals("kokoro", status.model());
        assertTrue(status.voices().stream().anyMatch(v -> "matcha_zh_en".equals(v.id())));
        assertTrue(status.voices().stream().anyMatch(v -> "zf_xiaoxiao".equals(v.id())));

        SynthesizedAudio first = service.synthesize(new ReaderTtsSynthesizeRequest("本地离线语音测试。", 1.1, "zm_yunxi"));
        SynthesizedAudio second = service.synthesize(new ReaderTtsSynthesizeRequest("本地离线语音测试。", 1.1, "zm_yunxi"));
        assertArrayEquals(wavBytes, first.bytes());
        assertArrayEquals(wavBytes, second.bytes());
        assertEquals("audio/wav", first.contentType());
        verify(speechSynthesisGateway, times(1))
                .synthesizeSpeech("本地离线语音测试。", "zm_yunxi", 1.1, "http://127.0.0.1:8090", 30);
    }

    @Test
    @SuppressWarnings("unchecked")
    void synthesizesViaAzureSpeechWithXmlEscapedSsmlAndStrictRegionCheck() throws Exception {
        when(configService.ttsProvider()).thenReturn("azure");
        when(configService.ttsAzureEnabled()).thenReturn(true);
        when(configService.ttsAzureRegion()).thenReturn("eastasia");
        when(configService.ttsAzureApiKey()).thenReturn("azure-sub-key-123");
        when(configService.ttsAzureVoice()).thenReturn("zh-CN-XiaoxiaoNeural");

        byte[] fakeMp3 = new byte[128];
        fakeMp3[0] = (byte) 0xFF;
        fakeMp3[1] = (byte) 0xFB;
        HttpResponse<InputStream> response = mock(HttpResponse.class);
        when(response.statusCode()).thenReturn(200);
        when(response.body()).thenAnswer(inv -> new ByteArrayInputStream(fakeMp3));
        when(response.headers()).thenReturn(
                HttpHeaders.of(Map.of("Content-Type", List.of("audio/mpeg")), (a, b) -> true)
        );
        when(httpClient.send(any(HttpRequest.class), any(HttpResponse.BodyHandler.class)))
                .thenReturn(response);

        String ssml = ReaderTtsSynthesisService.buildAzureSsml("zh-CN-XiaoxiaoNeural", 1.25, "A < B & \"C\"");
        assertTrue(ssml.contains("rate='+25%'"));
        assertTrue(ssml.contains("A &lt; B &amp; &quot;C&quot;"));

        SynthesizedAudio audio = service.synthesize(new ReaderTtsSynthesizeRequest("你好 Azure。", 1.25, null));
        assertArrayEquals(fakeMp3, audio.bytes());
        ArgumentCaptor<HttpRequest> captor = ArgumentCaptor.forClass(HttpRequest.class);
        verify(httpClient).send(captor.capture(), any(HttpResponse.BodyHandler.class));
        assertEquals(URI.create("https://eastasia.tts.speech.microsoft.com/cognitiveservices/v1"), captor.getValue().uri());
        assertEquals("azure-sub-key-123", captor.getValue().headers().firstValue("Ocp-Apim-Subscription-Key").orElse(""));

        // 注入非法区域编码必须拦截
        assertThrows(
                BusinessException.class,
                () -> service.synthesizeTest(new ReaderTtsTestRequest(
                        "azure", "试听", null, "evil.com#", "key", null, "zh-CN-XiaoxiaoNeural", 1.0
                ))
        );
    }

    @Test
    @SuppressWarnings("unchecked")
    void synthesizesOpenAiAndCachesRepeatedSentence() throws Exception {
        when(configService.ttsProvider()).thenReturn("openai");
        when(configService.ttsOpenAiEnabled()).thenReturn(true);
        when(configService.ttsOpenAiBaseUrl()).thenReturn("http://127.0.0.1:8880");
        when(configService.ttsOpenAiApiKey()).thenReturn("sk-local-demo");
        when(configService.ttsOpenAiModel()).thenReturn("kokoro");
        when(configService.ttsOpenAiVoice()).thenReturn("zf_xiaoxiao");

        byte[] fakeMp3 = new byte[128];
        fakeMp3[0] = (byte) 0xFF;
        fakeMp3[1] = (byte) 0xFB;

        HttpResponse<InputStream> response = mock(HttpResponse.class);
        when(response.statusCode()).thenReturn(200);
        when(response.body()).thenAnswer(inv -> new ByteArrayInputStream(fakeMp3));
        when(response.headers()).thenReturn(
                HttpHeaders.of(Map.of("Content-Type", List.of("audio/mpeg")), (a, b) -> true)
        );
        when(httpClient.send(any(HttpRequest.class), any(HttpResponse.BodyHandler.class)))
                .thenReturn(response);

        ReaderTtsConfigStatusDto status = service.getClientStatus();
        assertTrue(status.neuralEnabled());
        assertEquals("openai", status.provider());
        assertEquals("kokoro", status.model());
        assertEquals("zf_xiaoxiao", status.defaultVoice());

        SynthesizedAudio first = service.synthesize(new ReaderTtsSynthesizeRequest("第一句朗读。", 1.25, null));
        SynthesizedAudio second = service.synthesize(new ReaderTtsSynthesizeRequest("第一句朗读。", 1.25, null));

        assertArrayEquals(fakeMp3, first.bytes());
        assertArrayEquals(fakeMp3, second.bytes());
        assertEquals("audio/mpeg", first.contentType());
        verify(httpClient, times(1)).send(any(HttpRequest.class), any(HttpResponse.BodyHandler.class));
    }

    @Test
    @SuppressWarnings("unchecked")
    void adminTestDoesNotLeakSavedApiKeyToDifferentDraftHost() throws Exception {
        when(configService.ttsProvider()).thenReturn("openai");
        when(configService.ttsOpenAiBaseUrl()).thenReturn("http://127.0.0.1:8880");
        when(configService.ttsOpenAiApiKey()).thenReturn("sk-secret-saved");

        byte[] fakeMp3 = new byte[96];
        fakeMp3[0] = (byte) 0xFF;
        fakeMp3[1] = (byte) 0xFB;
        HttpResponse<InputStream> response = mock(HttpResponse.class);
        when(response.statusCode()).thenReturn(200);
        when(response.body()).thenAnswer(inv -> new ByteArrayInputStream(fakeMp3));
        when(response.headers()).thenReturn(
                HttpHeaders.of(Map.of("Content-Type", List.of("audio/mpeg")), (a, b) -> true)
        );
        when(httpClient.send(any(HttpRequest.class), any(HttpResponse.BodyHandler.class)))
                .thenReturn(response);

        service.synthesizeTest(new ReaderTtsTestRequest(
                "openai",
                "试听一句",
                "http://127.0.0.1:5050",
                null,
                null,
                "tts-1",
                "zh-CN-XiaoxiaoNeural",
                1.0
        ));

        ArgumentCaptor<HttpRequest> reqCaptor = ArgumentCaptor.forClass(HttpRequest.class);
        verify(httpClient).send(reqCaptor.capture(), any(HttpResponse.BodyHandler.class));
        assertEquals(URI.create("http://127.0.0.1:5050/v1/audio/speech"), reqCaptor.getValue().uri());
        assertTrue(reqCaptor.getValue().headers().firstValue("Authorization").isEmpty());
    }

    @Test
    @SuppressWarnings("unchecked")
    void adminTestReusesSavedApiKeyWhenOnlyTrailingSlashOrCaseDiffers() throws Exception {
        when(configService.ttsProvider()).thenReturn("openai");
        when(configService.ttsOpenAiBaseUrl()).thenReturn("http://127.0.0.1:8880");
        when(configService.ttsOpenAiApiKey()).thenReturn("sk-secret-saved");

        byte[] fakeMp3 = new byte[96];
        fakeMp3[0] = (byte) 0xFF;
        fakeMp3[1] = (byte) 0xFB;
        HttpResponse<InputStream> response = mock(HttpResponse.class);
        when(response.statusCode()).thenReturn(200);
        when(response.body()).thenAnswer(inv -> new ByteArrayInputStream(fakeMp3));
        when(response.headers()).thenReturn(
                HttpHeaders.of(Map.of("Content-Type", List.of("audio/mpeg")), (a, b) -> true)
        );
        when(httpClient.send(any(HttpRequest.class), any(HttpResponse.BodyHandler.class)))
                .thenReturn(response);

        service.synthesizeTest(new ReaderTtsTestRequest(
                "openai",
                "试听一句",
                "HTTP://127.0.0.1:8880/v1/",
                null,
                null,
                "kokoro",
                "zf_xiaoxiao",
                1.0
        ));

        ArgumentCaptor<HttpRequest> reqCaptor = ArgumentCaptor.forClass(HttpRequest.class);
        verify(httpClient).send(reqCaptor.capture(), any(HttpResponse.BodyHandler.class));
        assertEquals("Bearer sk-secret-saved", reqCaptor.getValue().headers().firstValue("Authorization").orElse(""));
    }

    @Test
    void rejectsQueryFragmentAndTraversalInDraftBaseUrl() {
        assertThrows(
                BusinessException.class,
                () -> ReaderTtsSynthesisService.resolveSpeechEndpoint("http://127.0.0.1:8080/internal#")
        );
        assertThrows(
                BusinessException.class,
                () -> ReaderTtsSynthesisService.resolveSpeechEndpoint("http://127.0.0.1:8080/internal?x=1")
        );
        assertThrows(
                BusinessException.class,
                () -> ReaderTtsSynthesisService.resolveSpeechEndpoint("http://127.0.0.1:8080/v1/../admin")
        );
    }

    @Test
    @SuppressWarnings("unchecked")
    void rejectsHttp200JsonErrorPageInsteadOfCachingAsAudio() throws Exception {
        when(configService.ttsProvider()).thenReturn("openai");
        when(configService.ttsOpenAiEnabled()).thenReturn(true);
        when(configService.ttsOpenAiBaseUrl()).thenReturn("http://127.0.0.1:8880");

        byte[] jsonErr = "{\"error\":{\"message\":\"invalid voice name for upstream gateway testing\"}}".getBytes();
        HttpResponse<InputStream> response = mock(HttpResponse.class);
        when(response.statusCode()).thenReturn(200);
        when(response.body()).thenAnswer(inv -> new ByteArrayInputStream(jsonErr));
        when(response.headers()).thenReturn(
                HttpHeaders.of(Map.of("Content-Type", List.of("application/json")), (a, b) -> true)
        );
        when(httpClient.send(any(HttpRequest.class), any(HttpResponse.BodyHandler.class)))
                .thenReturn(response);

        assertThrows(
                BusinessException.class,
                () -> service.synthesize(new ReaderTtsSynthesizeRequest("测试非音频拒绝", 1.0, null))
        );
    }

    @Test
    void rejectsCrlfInApiKeyAndVoiceIdentifier() {
        assertThrows(
                BusinessException.class,
                () -> service.synthesizeTest(new ReaderTtsTestRequest(
                        "openai",
                        "试听",
                        "http://127.0.0.1:8880",
                        null,
                        "sk-bad\r\nX-Injected: 1",
                        "kokoro",
                        "zf_xiaoxiao",
                        1.0
                ))
        );
        assertThrows(
                BusinessException.class,
                () -> service.synthesizeTest(new ReaderTtsTestRequest(
                        "openai",
                        "试听",
                        "http://127.0.0.1:8880",
                        null,
                        null,
                        "kokoro",
                        "zf_xiaoxiao\nforged-log",
                        1.0
                ))
        );
    }

    @Test
    void detectsExactAudioMimeFromMagicBytesAndStripsIllegalXmlChars() {
        byte[] wav = new byte[64];
        wav[0] = 'R'; wav[1] = 'I'; wav[2] = 'F'; wav[3] = 'F';
        wav[8] = 'W'; wav[9] = 'A'; wav[10] = 'V'; wav[11] = 'E';
        assertEquals("audio/wav", ReaderTtsSynthesisService.detectAudioMimeType(wav));

        byte[] webp = new byte[64];
        webp[0] = 'R'; webp[1] = 'I'; webp[2] = 'F'; webp[3] = 'F';
        webp[8] = 'W'; webp[9] = 'E'; webp[10] = 'B'; webp[11] = 'P';
        assertEquals(null, ReaderTtsSynthesisService.detectAudioMimeType(webp));

        byte[] ogg = new byte[] {'O', 'g', 'g', 'S', 0, 2};
        assertEquals("audio/ogg", ReaderTtsSynthesisService.detectAudioMimeType(ogg));

        String ssml = ReaderTtsSynthesisService.buildAzureSsml(
                "12-34-BadLang",
                1.0,
                "正常文本\u007F\uFFFF\uD800结束"
        );
        assertTrue(ssml.contains("xml:lang='zh-CN'"));
        assertTrue(ssml.contains("正常文本结束"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void exposesMultipleEnabledChannelsSimultaneouslyAndRoutesByUserSelection() throws Exception {
        when(configService.ttsProvider()).thenReturn("sidecar");
        when(configService.ttsSidecarEnabled()).thenReturn(true);
        when(configService.ttsSidecarVoice()).thenReturn("matcha_zh_en");
        when(configService.ttsAzureEnabled()).thenReturn(true);
        when(configService.ttsAzureRegion()).thenReturn("eastasia");
        when(configService.ttsAzureApiKey()).thenReturn("azure-key-demo");
        when(configService.ttsOpenAiEnabled()).thenReturn(false);

        ReaderTtsConfigStatusDto status = service.getClientStatus();
        assertTrue(status.neuralEnabled());
        assertEquals("sidecar", status.provider());
        assertEquals(2, status.providers().size());
        assertEquals("sidecar", status.providers().get(0).id());
        assertEquals("azure", status.providers().get(1).id());

        byte[] fakeMp3 = new byte[128];
        fakeMp3[0] = (byte) 0xFF;
        fakeMp3[1] = (byte) 0xFB;
        HttpResponse<InputStream> response = mock(HttpResponse.class);
        when(response.statusCode()).thenReturn(200);
        when(response.body()).thenAnswer(inv -> new ByteArrayInputStream(fakeMp3));
        when(response.headers()).thenReturn(
                HttpHeaders.of(Map.of("Content-Type", List.of("audio/mpeg")), (a, b) -> true)
        );
        when(httpClient.send(any(HttpRequest.class), any(HttpResponse.BodyHandler.class)))
                .thenReturn(response);

        // 用户显式选用同样已开放的 Azure 渠道（即便默认推荐是 sidecar），应直接路由至 Azure
        SynthesizedAudio azureAudio = service.synthesize(
                new ReaderTtsSynthesizeRequest("多渠道并存测试。", 1.0, "zh-CN-YunxiNeural", "azure")
        );
        assertArrayEquals(fakeMp3, azureAudio.bytes());

        // 用户请求未启用的 OpenAI 渠道，必须拒绝
        assertThrows(
                BusinessException.class,
                () -> service.synthesize(new ReaderTtsSynthesizeRequest("非法渠道。", 1.0, "alloy", "openai"))
        );
    }
}
