import 'package:flutter/material.dart';

/*
 * Is provider ka maqsad bottom navigation ka selected tab manage karna hai.
 */
class NavigationProvider extends ChangeNotifier {
  int _selectedIndex = 0;
  int _selectionGeneration = 0;

  /*
   * Is getter ka maqsad selected bottom navigation tab ka index dena hai.
   */
  int get selectedIndex => _selectedIndex;
  int get selectionGeneration => _selectionGeneration;

  /*
   * Is function ka maqsad valid tab index select karke UI update karna hai.
   */
  void changeIndex(int index) {
    if (index < 0 || index > 2) return;

    if (_selectedIndex == index) {
      if (index == 1) {
        _selectionGeneration++;
        notifyListeners();
      }
      return;
    }
    _selectedIndex = index;
    if (index == 1) _selectionGeneration++;
    notifyListeners();
  }

  /*
   * Is function ka maqsad login ke baad Home tab ko default select karna hai.
   */
  void showHome() {
    if (_selectedIndex == 0) return;
    _selectedIndex = 0;
    notifyListeners();
  }
}
