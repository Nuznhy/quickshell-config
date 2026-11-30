import QtQuick
import QtTest
import qs.modules.settings
import qs.services.diagnostics
import qs.services.audio
import qs.services.network
import qs.services.liquidctl
import qs.services.appearance

Item {
    id: fixture
    width: 720
    height: 600
    clip: true
    DiagnosticsPage {
        id: page
        width: 700
    }
    TestCase {
        name: "DiagnosticsPage"
        when: windowShown
        function cleanup() {
            Audio.errorMessage = "";
            NetworkState.statusError = "";
            AppTheming.targets = [];
        }
        function test_errors_include_connection_and_application_failures() {
            Audio.errorMessage = "Audio server unavailable.";
            NetworkState.statusError = "Network service unavailable.";
            AppTheming.targets = [
                {
                    name: "Example",
                    state: "error",
                    message: "Could not save colors."
                }
            ];
            compare(page.issueCount, 3);
            verify(page.serviceRows.find(row => row.name === "Application themes").error.includes("Could not save colors."));
        }
        function test_refresh_retries_reads_and_disabled_optional_probe() {
            const before = Audio.refreshCount;
            const probes = Liquidctl.refreshCount;
            const checks = Diagnostics.refreshCount;
            page.refreshChecks();
            compare(Audio.refreshCount, before + 1);
            compare(Liquidctl.refreshCount, probes + 1);
            compare(Diagnostics.refreshCount, checks + 1);
        }
        function test_live_timestamps_preserve_controls() {
            const card = findChild(page, "diagnostic-service-2");
            verify(card);
            Audio.lastSuccess = Date.now();
            compare(findChild(page, "diagnostic-service-2"), card);
            compare(card.modelData.lastSuccess, Audio.lastSuccess);
            verify(page.lastRead(Audio.lastSuccess).startsWith("Last successful read:"));
            compare(page.lastRead(0), "No successful read this session");
        }
        function test_narrow_layout() {
            page.width = 460;
            waitForRendering(page);
            const card = findChild(page, "diagnostic-service-2");
            verify(card.width <= page.width);
            grabImage(fixture).save("/tmp/quickshell-diagnostics.png");
            page.width = 700;
        }
    }
}
