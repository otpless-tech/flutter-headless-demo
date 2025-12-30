import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:otpless_headless_flutter/models.dart';
// ignore: depend_on_referenced_packages
import 'package:otpless_headless_flutter/otpless_flutter.dart';

void main() {
  runApp(const MyApp());
}

// Enum for log types
enum LogType { success, error, warning, info }

// LogEntry class to store message and type
class LogEntry {
  final String message;
  final LogType type;
  LogEntry(this.message, this.type);
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final Otpless _otpless = Otpless();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController otpController = TextEditingController();
  final List<LogEntry> _responseLogs = [];
  final ScrollController _scrollController = ScrollController();
  String appId = "YOUR_APPID";

  bool _isTruecallerInit = false;

  @override
  void initState() {
    super.initState();
    _otpless.initialize(appId);
    _otpless.setDevLogging(true);
    _otpless.setResponseCallback(_onOtplessResponse);
  }

  void _addLog(String message, LogType type) {
    setState(() {
      _responseLogs.add(LogEntry(message, type));
    });
    // Auto scroll to bottom
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });
  }

  void _onOtplessResponse(dynamic result) {
    _otpless.commitResponse(result);
    final responseType = result['responseType'];
    final statusCode = result['statusCode'];
    final response = result['response'];

    switch (responseType) {
      case "SDK_READY":
        if (statusCode == 200 && response?['success'] == true) {
          initTrueCaller();
          _addLog("✅ SDK is ready", LogType.success);
        } else {
          _addLog(
            "⚠️ SDK ready response unexpected: ${jsonEncode(result)}",
            LogType.warning,
          );
        }
        break;

      case "FAILED":
        final errorCode = response?['errorCode'] ?? "Unknown";
        final errorMessage = response?['errorMessage'] ?? "Unknown error";
        _addLog(
          "❌ SDK initialization failed [$errorCode]: $errorMessage",
          LogType.error,
        );
        break;

      case "INITIATE":
        if (statusCode == 200) {
          final requestId = response?['requestId'] ?? "N/A";
          final authType = response?['authType'] ?? "N/A";
          final deliveryChannel = response?['deliveryChannel'] ?? "N/A";
          _addLog(
            "🚀 Headless auth initiated\nRequest ID: $requestId\nAuth type: $authType\nDelivery via: $deliveryChannel",
            LogType.success,
          );
        } else {
          _addLog("⚠️ INITIATE failed: ${jsonEncode(result)}", LogType.warning);
        }
        break;

      case "OTP_AUTO_READ":
        final otp = response?['otp'] ?? "N/A";
        otpController.text = otp;
        _addLog("📩 OTP auto-read: $otp", LogType.info);
        break;

      case "VERIFY":
        if (statusCode == 200) {
          _addLog("✔️ Verification successful", LogType.success);
        } else {
          final errorCode = response?['errorCode'] ?? "Unknown";
          final errorMessage =
              response?['errorMessage'] ?? "Verification failed";
          _addLog(
            "❌ Verification failed [$errorCode]: $errorMessage",
            LogType.error,
          );
        }
        break;

      case "DELIVERY_STATUS":
        final authType = response?['authType'] ?? "N/A";
        final deliveryChannel = response?['deliveryChannel'] ?? "N/A";
        final delivered = response?['communicationDelivered'] == true
            ? "Yes"
            : "No";
        _addLog(
          "📬 Delivery Status\nAuth type: $authType\nChannel: $deliveryChannel\nDelivered: $delivered",
          LogType.info,
        );
        break;

      case "ONETAP":
        if (statusCode == 200) {
          // final token = response['idToken'];
          _addLog("🔑 OneTap Success: $response", LogType.success);
        }
        break;

      case "FALLBACK_TRIGGERED":
        final newChannel = response?['deliveryChannel'] ?? "N/A";
        _addLog("⚡ Fallback triggered via: $newChannel", LogType.warning);
        break;

      default:
        _addLog("❔ Unknown response type: $responseType", LogType.info);
    }
  }

  void startPhoneAuth() {
    final phone = phoneController.text.trim();
    if (phone.isEmpty) {
      debugPrint("Phone is empty");
      return;
    }
    final Map<String, dynamic> args = {"phone": phone, "countryCode": "+91"};
    _otpless.start(_onOtplessResponse, args);
  }

  void verifyPhoneOtp() {
    final phone = phoneController.text.trim();
    final otp = otpController.text.trim();
    if (phone.isEmpty || otp.isEmpty) {
      debugPrint("Phone or OTP is empty");
      return;
    }
    final Map<String, dynamic> args = {
      "phone": phone,
      "countryCode": "+91",
      "otp": otp,
    };
    _otpless.start(_onOtplessResponse, args);
  }

  Future<void> initTrueCaller() async {
    const OtplessTruecallerConfig config = OtplessTruecallerConfig(
      footerType: OTFooterType.footerTypeAnotherMethod,
    );
    const OtplessTruecallerRequest request = OtplessTruecallerRequest(
      config: config,
    );
    bool isInit = await _otpless.initTrueCaller(request);
    setState(() {
      _isTruecallerInit = isInit; // returns bool
    });
    print("init truecaller result: $isInit");
  }

  void startTruecaller() {
    final Map<String, dynamic> args = {"channelType": "TRUE_CALLER"};
    _otpless.start(_onOtplessResponse, args);
  }

  Color _getLogColor(LogType type) {
    switch (type) {
      case LogType.success:
        return Colors.green;
      case LogType.error:
        return Colors.red;
      case LogType.warning:
        return Colors.orange;
      case LogType.info:
      default:
        return Colors.blue;
    }
  }

  @override
  void dispose() {
    phoneController.dispose();
    otpController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(
        primarySwatch: Colors.teal,
        brightness: Brightness.light,
      ),
      home: Scaffold(
        appBar: AppBar(centerTitle: true),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                Card(
                  elevation: 4,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      children: [
                        TextField(
                          controller: phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: "Phone Number",
                            prefixText: "+91 ",
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          controller: otpController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: "OTP",
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: ElevatedButton(
                                onPressed: startPhoneAuth,
                                child: const Text("Start Auth"),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: verifyPhoneOtp,
                                child: const Text("Verify OTP"),
                              ),
                            ),
                          ],
                        ),

                        Visibility(
                          visible: _isTruecallerInit,
                          replacement: const SizedBox.shrink(),
                          child: SizedBox(
                            width: double.infinity,
                            child: Expanded(
                              child: ElevatedButton(
                                onPressed: startTruecaller,
                                child: const Text("Start Truecaller"),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Otpless Responses",
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                          ),
                        ),
                        const Divider(),
                        Expanded(
                          child: _responseLogs.isEmpty
                              ? const Center(
                                  child: Text(
                                    "No logs yet",
                                    style: TextStyle(color: Colors.grey),
                                  ),
                                )
                              : ListView.builder(
                                  controller: _scrollController,
                                  reverse: false,
                                  itemCount: _responseLogs.length,
                                  itemBuilder: (context, index) {
                                    final log = _responseLogs[index];
                                    return Card(
                                      elevation: 2,
                                      margin: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: Text(
                                          log.message,
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: _getLogColor(log.type),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
