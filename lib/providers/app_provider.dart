import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../models/student.dart';
import '../models/job.dart';
import '../models/reminder.dart';
import '../models/study_plan.dart';

class AppProvider extends ChangeNotifier {
  Student? _student;
  List<Job> _allJobs = [];
  List<String> _bookmarkedJobIds = [];
  List<Reminder> _reminders = [];
  List<StudyPlan> _studyPlans = [];
  bool _isLoading = false;
  bool _isLoadingJobs = false;
  String _selectedJobType = 'All';
  double _minCgpaFilter = 0.0;

  Student? get student => _student;
  bool get isLoading => _isLoading;
  bool get isLoadingJobs => _isLoadingJobs;
  String get selectedJobType => _selectedJobType;
  double get minCgpaFilter => _minCgpaFilter;
  List<Reminder> get reminders => _reminders;
  List<StudyPlan> get studyPlans => _studyPlans;

  List<Job> get eligibleJobs {
    if (_student == null) return [];
    return _allJobs.where((job) {
      final typeMatch = _selectedJobType == 'All' || job.type == _selectedJobType;
      final cgpaFilterMatch = job.minCgpa >= _minCgpaFilter;
      final eligible = job.isEligible(
        studentCgpa: _student!.cgpa,
        studentSkills: _student!.skills,
        studentDegree: _student!.degree,
      );
      return typeMatch && cgpaFilterMatch && eligible;
    }).toList();
  }

  List<Job> get bookmarkedJobs =>
      _allJobs.where((j) => _bookmarkedJobIds.contains(j.id)).toList();

  List<Reminder> get upcomingReminders => _reminders
      .where((r) => !r.isCompleted && r.reminderDate.isAfter(DateTime.now()))
      .toList();

  List<Reminder> get overdueReminders =>
      _reminders.where((r) => r.isOverdue).toList();

  void initializeSampleData() {
    if (_student == null) {
      _student = Student(
        id: 'default_user',
        name: 'Student',
        email: 'student@example.com',
        degree: 'B.Tech',
        cgpa: 8.0,
        skills: ['Flutter', 'Dart', 'Python'],
        college: 'Example College',
        graduationYear: 2025,
      );
    }
    _loadFromPrefs();
    fetchJobsFromApi();
    notifyListeners();
  }

  void initializeStudent() => initializeSampleData();

  Future<void> fetchJobsFromApi() async {
    _isLoadingJobs = true;
    notifyListeners();
    try {
      final responses = await Future.wait([
        http.get(Uri.parse('https://remotive.com/api/remote-jobs?category=software-dev&limit=30')),
        http.get(Uri.parse('https://remotive.com/api/remote-jobs?category=data&limit=15')),
      ]);
      final List<Job> fetchedJobs = [];
      for (final response in responses) {
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          for (final jobData in (data['jobs'] as List)) {
            try {
              fetchedJobs.add(_jobFromRemotive(jobData));
            } catch (_) {}
          }
        }
      }
      _allJobs = fetchedJobs.isNotEmpty ? fetchedJobs : _sampleJobs();
    } catch (e) {
      _allJobs = _sampleJobs();
    }
    _isLoadingJobs = false;
    notifyListeners();
  }

  Job _jobFromRemotive(Map<String, dynamic> data) {
    final tags = (data['tags'] as List? ?? []).map((t) => t.toString()).toList();
    final titleLower = (data['title'] ?? '').toString().toLowerCase();
    String type = titleLower.contains('intern') ? 'Internship' : 'Full-time';
    String? salary = data['salary'];
    if (salary != null && salary.isEmpty) salary = null;
    return Job(
      id: data['id'].toString(),
      title: data['title'] ?? 'Unknown Title',
      company: data['company_name'] ?? 'Unknown Company',
      description: _stripHtml(data['description'] ?? ''),
      location: data['candidate_required_location'] ?? 'Remote',
      type: type,
      minCgpa: 0.0,
      requiredSkills: tags.take(5).toList(),
      eligibleDegrees: ['Any'],
      deadline: DateTime.now().add(const Duration(days: 30)),
      salary: salary,
      applyLink: data['url'],
    );
  }

  String _stripHtml(String html) {
    final stripped = html.replaceAll(RegExp(r'<[^>]*>'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
    return stripped.length > 300 ? stripped.substring(0, 300) : stripped;
  }

  List<Job> _sampleJobs() => [
    Job(id: '1', title: 'Flutter Developer Intern', company: 'Google', location: 'Remote', type: 'Internship', description: 'Work on Flutter mobile apps with the Google team.', requiredSkills: ['Flutter', 'Dart', 'Firebase'], eligibleDegrees: ['B.Tech', 'Any'], minCgpa: 7.5, applyLink: 'https://careers.google.com', deadline: DateTime.now().add(const Duration(days: 30)), salary: '50,000/month'),
    Job(id: '2', title: 'Android Developer Intern', company: 'Samsung', location: 'Bangalore', type: 'Internship', description: 'Build Android apps for Samsung devices.', requiredSkills: ['Android', 'Kotlin', 'Java'], eligibleDegrees: ['B.Tech', 'Any'], minCgpa: 7.0, applyLink: 'https://samsung.com/careers', deadline: DateTime.now().add(const Duration(days: 45)), salary: '40,000/month'),
    Job(id: '3', title: 'Full Stack Developer', company: 'Infosys', location: 'Pune', type: 'Full-time', description: 'Develop web apps using React and Node.js.', requiredSkills: ['React', 'Node.js', 'MongoDB'], eligibleDegrees: ['B.Tech', 'Any'], minCgpa: 6.5, applyLink: 'https://infosys.com/careers', deadline: DateTime.now().add(const Duration(days: 60)), salary: '8 LPA'),
    Job(id: '4', title: 'ML Engineer Intern', company: 'Microsoft', location: 'Hyderabad', type: 'Internship', description: 'Work on machine learning models at Microsoft Research.', requiredSkills: ['Python', 'TensorFlow', 'Machine Learning'], eligibleDegrees: ['B.Tech', 'M.Tech', 'Any'], minCgpa: 8.0, applyLink: 'https://microsoft.com/careers', deadline: DateTime.now().add(const Duration(days: 20)), salary: '60,000/month'),
    Job(id: '5', title: 'Backend Developer', company: 'Razorpay', location: 'Bangalore', type: 'Full-time', description: 'Build scalable backend services for payment transactions.', requiredSkills: ['Python', 'Django', 'PostgreSQL'], eligibleDegrees: ['B.Tech', 'Any'], minCgpa: 7.0, applyLink: 'https://razorpay.com/careers', deadline: DateTime.now().add(const Duration(days: 15)), salary: '12 LPA'),
  ];

  Future<String?> saveProfile(Student student) async {
    _student = student;
    await _saveToPrefs();
    notifyListeners();
    return null;
  }

  Future<String?> updateStudent(Student updated) async {
    _student = updated;
    await _saveToPrefs();
    notifyListeners();
    return null;
  }

  Future<String?> updateProfile(Student updated) => updateStudent(updated);

  void setJobTypeFilter(String type) { _selectedJobType = type; notifyListeners(); }
  void setMinCgpaFilter(double value) { _minCgpaFilter = value; notifyListeners(); }
  bool isBookmarked(String jobId) => _bookmarkedJobIds.contains(jobId);

  Future<void> toggleBookmark(String jobId) async {
    _bookmarkedJobIds.contains(jobId) ? _bookmarkedJobIds.remove(jobId) : _bookmarkedJobIds.add(jobId);
    await _saveToPrefs();
    notifyListeners();
  }

  Future<void> addReminder(Reminder reminder) async {
    _reminders.add(reminder);
    await _saveToPrefs();
    notifyListeners();
  }

  Future<void> deleteReminder(String reminderId) async {
    _reminders.removeWhere((r) => r.id == reminderId);
    await _saveToPrefs();
    notifyListeners();
  }

  Future<void> toggleReminderComplete(String reminderId) async {
    final index = _reminders.indexWhere((r) => r.id == reminderId);
    if (index != -1) {
      _reminders[index].isCompleted = !_reminders[index].isCompleted;
      await _saveToPrefs();
      notifyListeners();
    }
  }

  Future<void> addStudyPlan(StudyPlan plan) async {
    _studyPlans.add(plan);
    await _saveToPrefs();
    notifyListeners();
  }

  Future<void> deleteStudyPlan(String planId) async {
    _studyPlans.removeWhere((p) => p.id == planId);
    await _saveToPrefs();
    notifyListeners();
  }

  Future<void> toggleTopicCompletion(String planId, String topic) async {
    final index = _studyPlans.indexWhere((p) => p.id == planId);
    if (index != -1) {
      final current = _studyPlans[index].completionStatus[topic] ?? false;
      _studyPlans[index].completionStatus[topic] = !current;
      await _saveToPrefs();
      notifyListeners();
    }
  }

  Future<void> _saveToPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    if (_student != null) prefs.setString('student', jsonEncode(_student!.toMap()));
    prefs.setString('bookmarks', jsonEncode(_bookmarkedJobIds));
    prefs.setString('reminders', jsonEncode(_reminders.map((r) => r.toMap()).toList()));
    prefs.setString('studyPlans', jsonEncode(_studyPlans.map((p) => p.toMap()).toList()));
  }

  Future<void> _loadFromPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    final studentStr = prefs.getString('student');
    if (studentStr != null) _student = Student.fromMap(jsonDecode(studentStr));
    final bookmarksStr = prefs.getString('bookmarks');
    if (bookmarksStr != null) _bookmarkedJobIds = List<String>.from(jsonDecode(bookmarksStr));
    final remindersStr = prefs.getString('reminders');
    if (remindersStr != null) {
      _reminders = (jsonDecode(remindersStr) as List).map((r) => Reminder.fromMap(r)).toList();
    }
    final studyPlansStr = prefs.getString('studyPlans');
    if (studyPlansStr != null) {
      _studyPlans = (jsonDecode(studyPlansStr) as List).map((p) => StudyPlan.fromMap(p)).toList();
    }
  }
}
