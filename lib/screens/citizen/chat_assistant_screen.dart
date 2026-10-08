import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../database/db_helper.dart';
import '../../models/report_model.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../services/openrouter_service.dart';
import '../../utils/constants.dart';
import 'my_reports_screen.dart';
import 'new_report_screen.dart';

/// Assistant contextuel Caniv'Alert (OpenRouter)
class ChatAssistantScreen extends StatefulWidget {
  const ChatAssistantScreen({super.key});

  @override
  State<ChatAssistantScreen> createState() => _ChatAssistantScreenState();
}

class _ChatAssistantScreenState extends State<ChatAssistantScreen> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  List<ReportModel> _userReports = [];
  bool _isSending = false;
  bool _contextLoaded = false;

  UserModel? get _user => context.read<AuthProvider>().currentUser;

  @override
  void initState() {
    super.initState();
    _loadContext();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadContext() async {
    final user = _user;
    if (user == null) return;

    try {
      final reports = await DBHelper.instance.getReportsByUserId(user.id);
      if (!mounted) return;
      setState(() {
        _userReports = reports;
        _contextLoaded = true;
      });
    } catch (e) {
      debugPrint("❌ [ChatAssistant] Contexte indisponible : $e");
      if (mounted) {
        setState(() => _contextLoaded = true);
      }
    }
  }

  String _buildSystemPrompt() {
    final user = _user;
    final buffer = StringBuffer()
      ..writeln(
        "Tu es l'assistant officiel de CANIV'ALERT, une application malgache "
        "développée à Toliara (Madagascar), qui permet aux citoyens de signaler "
        "des caniveaux obstrués pour prévenir les inondations, notamment à Toliara.",
      )
      ..writeln()
      ..writeln("Consignes :")
      ..writeln("- Réponds TOUJOURS en français, de façon directe et concise.")
      ..writeln(
        "- Écris en texte simple : n'utilise JAMAIS d'astérisques (*), "
        "de tirets de liste, de **gras** ou de markdown.",
      )
      ..writeln("- Personnalise tes réponses avec le contexte fourni.")
      ..writeln(
        "- Donne des conseils de prévention des inondations quand c'est pertinent.",
      )
      ..writeln(
        "- Ne réponds que sur des sujets liés à l'app, aux caniveaux "
        "et à la prévention des inondations.",
      );

    if (user != null) {
      buffer
        ..writeln()
        ..writeln("Contexte utilisateur :")
        ..writeln("- Prénom : ${user.name}")
        ..writeln("- Rôle : ${user.isAdmin ? 'Administrateur' : 'Citoyen'}");
    }

    if (_userReports.isNotEmpty) {
      buffer
        ..writeln()
        ..writeln(
          "Ses signalements (${_userReports.length} au total, les plus récents d'abord) :",
        );
      final recent = _userReports.take(5).toList();
      for (var i = 0; i < recent.length; i++) {
        final r = recent[i];
        final date = r.createdAt.toLocal().toString().split(' ').first;
        final obs = r.observation.trim().isEmpty
            ? '(sans observation)'
            : r.observation.trim();
        buffer.writeln(
          '  ${i + 1}. ${AppConstants.statusLabel(r.status)}, obstruction ${AppConstants.obstructionLabel(r.obstructionLevel).toLowerCase()}, '
          '$date — $obs',
        );
      }
    }

    return buffer.toString();
  }

  Future<void> _sendMessage(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || _isSending) return;

    FocusScope.of(context).unfocus();
    _controller.clear();

    setState(() {
      _messages.add(ChatMessage(role: 'user', content: trimmed));
      _isSending = true;
    });
    _scrollToBottom();

    final rawReply = await OpenRouterService.instance.sendChat(
      _messages,
      systemPrompt: _buildSystemPrompt(),
    );

    if (!mounted) return;

    final reply = rawReply.replaceAll('*', '').trim();
    if (reply.isEmpty) {
      setState(() {
        _messages.removeWhere((m) => m.role == 'user' && m.content == trimmed);
        _isSending = false;
      });
      _showError("L'assistant n'a pas pu répondre. Réessaie.");
      return;
    }

    setState(() {
      _messages.add(ChatMessage(role: 'assistant', content: reply));
      _isSending = false;
    });
    _scrollToBottom();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppConstants.warningOrange,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.all(16),
      ),
    );
  }

  void _openScreen(Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final isConfigured = OpenRouterService.instance.isConfigured;
    final userName = _user?.name.split(' ').first ?? '';

    return Scaffold(
      backgroundColor: const Color(0xFFF7F9FC),
      appBar: AppBar(
        backgroundColor: AppConstants.primaryDarkBlue,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Row(
          children: [
            CircleAvatar(
              radius: 14,
              backgroundColor: AppConstants.accentGreen,
              child: Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white,
                size: 16,
              ),
            ),
            SizedBox(width: 10),
            Text(
              "Assistant IA",
              style: TextStyle(fontWeight: FontWeight.w700, letterSpacing: 0.2),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          // ─── Bandeau info ───
          _buildInfoBanner(isConfigured),

          // ─── Actions rapides ───
          _buildQuickActions(),

          // ─── Messages ───
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              itemCount: _messages.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _buildWelcomeCard(userName, isConfigured);
                }
                final message = _messages[index - 1];
                return _buildBubble(message);
              },
            ),
          ),

          // ─── Zone de saisie ───
          _buildInputArea(),
        ],
      ),
    );
  }

  Widget _buildInfoBanner(bool isConfigured) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      color: isConfigured
          ? AppConstants.primaryDarkBlue
          : AppConstants.warningOrange,
      child: Row(
        children: [
          Icon(
            isConfigured
                ? Icons.auto_awesome_rounded
                : Icons.warning_amber_rounded,
            size: 16,
            color: Colors.white,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isConfigured
                  ? "Assistant Caniv’Alert"
                  : "Connectez-vous pour utiliser l’assistant",
              style: const TextStyle(color: Colors.white, fontSize: 11.5),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: _QuickAction(
              icon: Icons.report_rounded,
              label: "Signaler",
              color: AppConstants.accentGreen,
              onTap: () => _openScreen(const NewReportScreen()),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _QuickAction(
              icon: Icons.list_alt_rounded,
              label: "Mes signalements",
              color: AppConstants.primaryBlue,
              onTap: () => _openScreen(const MyReportsScreen()),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _QuickAction(
              icon: Icons.lightbulb_rounded,
              label: "Conseils",
              color: const Color(0xFFF59E0B),
              onTap: () => _sendMessage(
                "Donne-moi des conseils pour prévenir les inondations à Toliara.",
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWelcomeCard(String userName, bool isConfigured) {
    final reportCount = _userReports.length;

    return Container(
      margin: const EdgeInsets.only(top: 8, bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            AppConstants.accentGreen.withValues(alpha: 0.10),
            AppConstants.primaryBlue.withValues(alpha: 0.06),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: AppConstants.accentGreen.withValues(alpha: 0.25),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppConstants.accentGreen,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: 10),
              const Text(
                "Bienvenue !",
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: AppConstants.primaryDarkBlue,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            _contextLoaded && !isConfigured
                ? "Connectez-vous avec une connexion Internet pour utiliser l’assistant."
                : userName.isNotEmpty
                ? "Bonjour $userName — je connais "
                      "tes $reportCount signalement${reportCount > 1 ? 's' : ''} et je peux "
                      "te conseiller sur la prévention des inondations. Pose-moi ta question !"
                : "Je suis l'assistant contextuel Caniv'Alert : pose-moi tes questions sur "
                      "les signalements de caniveaux et la prévention des inondations.",
            style: const TextStyle(
              fontSize: 13,
              color: AppConstants.textPrimary,
              height: 1.45,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBubble(ChatMessage message) {
    final isUser = message.role == 'user';

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.78,
        ),
        decoration: BoxDecoration(
          gradient: isUser
              ? const LinearGradient(
                  colors: [Color(0xFF134074), Color(0xFF0B5394)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
              : null,
          color: isUser ? null : Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(18),
            topRight: const Radius.circular(18),
            bottomLeft: Radius.circular(isUser ? 18 : 4),
            bottomRight: Radius.circular(isUser ? 4 : 18),
          ),
          border: isUser
              ? null
              : Border.all(color: const Color(0xFFE2E8F0), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Text(
          message.content,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.45,
            color: isUser ? Colors.white : AppConstants.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _buildInputArea() {
    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 10,
              offset: const Offset(0, -2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
                ),
                child: TextField(
                  controller: _controller,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  onSubmitted: _sendMessage,
                  decoration: const InputDecoration(
                    hintText: "Pose ta question...",
                    hintStyle: TextStyle(
                      color: AppConstants.textSecondary,
                      fontSize: 14,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            SizedBox(
              width: 48,
              height: 48,
              child: ElevatedButton(
                onPressed: _isSending
                    ? null
                    : () => _sendMessage(_controller.text),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppConstants.accentGreen,
                  disabledBackgroundColor: AppConstants.accentGreen.withValues(
                    alpha: 0.5,
                  ),
                  shape: const CircleBorder(),
                  padding: EdgeInsets.zero,
                  elevation: 3,
                ),
                child: _isSending
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      )
                    : const Icon(
                        Icons.send_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bouton d'action rapide
class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color color;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: color.withValues(alpha: 0.20), width: 1),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 18, color: color),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: AppConstants.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
