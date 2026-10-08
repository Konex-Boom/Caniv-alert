import 'dart:io';

import 'package:flutter/material.dart';

ImageProvider provider(String path) => FileImage(File(path));
