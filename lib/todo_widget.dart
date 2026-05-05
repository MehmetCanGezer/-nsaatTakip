import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'main.dart';

class TodoWidget extends StatelessWidget {
  const TodoWidget({super.key});

  @override
  Widget build(BuildContext context) {
    final finance = context.watch<FinanceProvider>();

    // Görevleri sıralama: Tamamlanmamışlar üstte, tarihleri en yakın olanlar en üstte
    final todos = finance.todos.toList();
    todos.sort((a, b) {
      if (a.isCompleted && !b.isCompleted) return 1;
      if (!a.isCompleted && b.isCompleted) return -1;
      return a.dueDate.compareTo(b.dueDate);
    });

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              "Akıllı Yapılacaklar",
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 0.5,
              ),
            ),
            IconButton(
              onPressed: () => _showAddTodoModal(context),
              icon: const Icon(
                Icons.add_task,
                color: Color(0xFFFFD700),
                size: 32,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        if (todos.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.03),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: const Text(
              "Harika! Bekleyen hiçbir göreviniz yok.",
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white54, fontSize: 16),
            ),
          )
        else
          ListView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: todos.length,
            itemBuilder: (context, index) {
              final todo = todos[index];
              return _buildTodoItem(context, todo);
            },
          ),
      ],
    );
  }

  Widget _buildTodoItem(BuildContext context, TodoItem todo) {
    final isDueSoon =
        !todo.isCompleted &&
        todo.dueDate.difference(DateTime.now()).inHours < 24;
    final formatter = DateFormat('dd MMM, HH:mm', 'tr_TR');

    Color priorityColor;
    switch (todo.priority) {
      case TodoPriority.low:
        priorityColor = const Color(0xFF39FF14); // Yeşil
        break;
      case TodoPriority.normal:
        priorityColor = const Color(0xFFFFD700); // Sarı
        break;
      case TodoPriority.high:
        priorityColor = const Color(0xFFFF3131); // Kırmızı
        break;
    }

    return Dismissible(
      key: Key(todo.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) {
        HapticFeedback.heavyImpact();
        context.read<FinanceProvider>().removeTodo(todo.id);
      },
      background: Container(
        alignment: Alignment.centerRight,
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.only(right: 24),
        decoration: BoxDecoration(
          color: const Color(0xFFFF3131),
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white, size: 32),
      ),
      child: GestureDetector(
        onTap: () {
          HapticFeedback.selectionClick();
          context.read<FinanceProvider>().toggleTodo(todo.id);
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: todo.isCompleted
                ? Colors.white.withValues(alpha: 0.02)
                : Colors.white.withValues(alpha: 0.05),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isDueSoon
                  ? const Color(0xFFFF3131).withValues(alpha: 0.5)
                  : priorityColor.withValues(
                      alpha: todo.isCompleted ? 0.1 : 0.3,
                    ),
              width: isDueSoon ? 1.5 : 1,
            ),
            boxShadow: [
              if (isDueSoon && !todo.isCompleted)
                BoxShadow(
                  color: const Color(0xFFFF3131).withValues(alpha: 0.15),
                  blurRadius: 15,
                  spreadRadius: 1,
                ),
            ],
          ),
          child: Row(
            children: [
              // Onay Kutusu
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: todo.isCompleted
                      ? const Color(0xFF39FF14).withValues(alpha: 0.2)
                      : Colors.transparent,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: todo.isCompleted
                        ? const Color(0xFF39FF14)
                        : Colors.white54,
                    width: 2,
                  ),
                ),
                child: todo.isCompleted
                    ? const Icon(
                        Icons.check,
                        size: 18,
                        color: Color(0xFF39FF14),
                      )
                    : null,
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      todo.title,
                      style: TextStyle(
                        color: todo.isCompleted ? Colors.white38 : Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        decoration: todo.isCompleted
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                      ),
                    ),
                    if (todo.description.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        todo.description,
                        style: TextStyle(
                          color: todo.isCompleted
                              ? Colors.white24
                              : Colors.white60,
                          fontSize: 13,
                          decoration: todo.isCompleted
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              // Öncelik ve Zaman Bilgisi
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (isDueSoon && !todo.isCompleted)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF3131).withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        "YAKLAŞTI!",
                        style: TextStyle(
                          color: Color(0xFFFF3131),
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    )
                  else
                    Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: priorityColor,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: priorityColor.withValues(alpha: 0.5),
                            blurRadius: 6,
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    formatter.format(todo.dueDate),
                    style: TextStyle(
                      color: todo.isCompleted ? Colors.white24 : Colors.white54,
                      fontSize: 12,
                      decoration: todo.isCompleted
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Lüks Modal Penceresi (Görev Ekleme)
  Future<void> _showAddTodoModal(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    TodoPriority selectedPriority = TodoPriority.normal;
    DateTime selectedDate = DateTime.now().add(
      const Duration(days: 1),
    ); // Varsayılan: Yarın

    await showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: "Görev Ekle",
      barrierColor: Colors.black.withValues(alpha: 0.6),
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (context, anim1, anim2) {
        return StatefulBuilder(
          builder: (context, setStateModal) {
            return Scaffold(
              backgroundColor: Colors.transparent,
              body: Center(
                child: SingleChildScrollView(
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                    child: Container(
                      margin: const EdgeInsets.all(24),
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1E1E1E).withValues(alpha: 0.8),
                        borderRadius: BorderRadius.circular(30),
                        border: Border.all(
                          color: const Color(0xFFFFD700).withValues(alpha: 0.4),
                          width: 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(
                              0xFFFFD700,
                            ).withValues(alpha: 0.1),
                            blurRadius: 40,
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Yeni Görev Ekle",
                            style: TextStyle(
                              color: Color(0xFFFFD700),
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 24),
                          LuxuryInput(
                            hint: "Görev Başlığı",
                            controller: titleCtrl,
                          ),
                          LuxuryInput(
                            hint: "Açıklama (Opsiyonel)",
                            controller: descCtrl,
                          ),
                          const SizedBox(height: 16),

                          const Text(
                            "Öncelik Durumu",
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: TodoPriority.values.map((priority) {
                              final isSelected = selectedPriority == priority;
                              Color pColor = priority == TodoPriority.low
                                  ? const Color(0xFF39FF14)
                                  : priority == TodoPriority.normal
                                  ? const Color(0xFFFFD700)
                                  : const Color(0xFFFF3131);
                              String pText = priority == TodoPriority.low
                                  ? "Düşük"
                                  : priority == TodoPriority.normal
                                  ? "Normal"
                                  : "Yüksek";
                              return Expanded(
                                child: GestureDetector(
                                  onTap: () => setStateModal(
                                    () => selectedPriority = priority,
                                  ),
                                  child: Container(
                                    margin: const EdgeInsets.only(right: 8),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 12,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isSelected
                                          ? pColor.withValues(alpha: 0.2)
                                          : Colors.white.withValues(
                                              alpha: 0.05,
                                            ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: isSelected
                                            ? pColor
                                            : Colors.transparent,
                                      ),
                                    ),
                                    child: Center(
                                      child: Text(
                                        pText,
                                        style: TextStyle(
                                          color: isSelected
                                              ? pColor
                                              : Colors.white54,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 24),

                          const Text(
                            "Bitiş Tarihi & Saati",
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 12),
                          GestureDetector(
                            onTap: () async {
                              final d = await showDatePicker(
                                context: context,
                                initialDate: selectedDate,
                                firstDate: DateTime.now(),
                                lastDate: DateTime(2100),
                              );
                              if (d != null) {
                                if (!context.mounted) return;
                                final t = await showTimePicker(
                                  context: context,
                                  initialTime: TimeOfDay.fromDateTime(
                                    selectedDate,
                                  ),
                                );
                                if (t != null) {
                                  setStateModal(
                                    () => selectedDate = DateTime(
                                      d.year,
                                      d.month,
                                      d.day,
                                      t.hour,
                                      t.minute,
                                    ),
                                  );
                                }
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.05),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_month,
                                    color: Color(0xFFFFD700),
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    DateFormat(
                                      'dd MMM yyyy - HH:mm',
                                      'tr_TR',
                                    ).format(selectedDate),
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 32),

                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFFD700),
                              foregroundColor: Colors.black,
                              minimumSize: const Size(double.infinity, 56),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () {
                              if (titleCtrl.text.isEmpty) return;
                              HapticFeedback.heavyImpact();
                              context.read<FinanceProvider>().addTodo(
                                TodoItem(
                                  id: DateTime.now().millisecondsSinceEpoch
                                      .toString(),
                                  title: titleCtrl.text,
                                  description: descCtrl.text,
                                  priority: selectedPriority,
                                  dueDate: selectedDate,
                                ),
                              );
                              Navigator.pop(context);
                            },
                            child: const Text(
                              "GÖREVİ KAYDET",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class LuxuryInput extends StatelessWidget {
  final String hint;
  final TextEditingController controller;
  final TextInputType? type;
  final List<TextInputFormatter>? formatters;
  final Color focusColor;
  final String? prefixText;

  const LuxuryInput({
    super.key,
    required this.hint,
    required this.controller,
    this.type,
    this.formatters,
    this.focusColor = const Color(0xFFFFD700), // Varsayılan renk eklendi
    this.prefixText,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16.0),
      child: TextField(
        controller: controller,
        keyboardType: type,
        inputFormatters: formatters,
        style: const TextStyle(color: Colors.white),
        decoration: InputDecoration(
          labelText: hint,
          labelStyle: const TextStyle(color: Colors.white54),
          prefixText: prefixText,
          prefixStyle: const TextStyle(color: Colors.white70),
          filled: true,
          fillColor: Colors.white.withOpacity(0.03),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(16),
            borderSide: BorderSide(color: focusColor, width: 2),
          ),
        ),
      ),
    );
  }
}
