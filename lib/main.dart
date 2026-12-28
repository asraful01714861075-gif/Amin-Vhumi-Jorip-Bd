import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:amin_bhumi_jorip/main.dart';

void main() {
  test('polygon area uses shoelace calculation', () {
    expect(polygonArea(const [Offset(0, 0), Offset(10, 0), Offset(10, 5), Offset(0, 5)]), 50);
  });
  test('polygon perimeter sums all edges', () {
    expect(polygonPerimeter(const [Offset(0, 0), Offset(10, 0), Offset(10, 5), Offset(0, 5)]), 30);
  });
}
