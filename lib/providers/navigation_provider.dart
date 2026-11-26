import 'package:flutter/material.dart';

/*
 * Is provider ka maqsad bottom navigation ka selected tab manage karna hai.
 */
class NavigationProvider extends ChangeNotifier {
  int _selectedIndex = 0;

  /*
   * Is getter ka maqsad selected bottom navigation tab ka index dena hai.
   */
  int get selectedIndex => _selectedIndex;

  /*
   * Is function ka maqsad valid tab index select karke UI update karna hai.
   */
  void changeIndex(int index) {
    if (index < 0 || index > 2) return;

    _selectedIndex = index;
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
