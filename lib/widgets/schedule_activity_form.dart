import 'package:card_sync_ai/configs/common_style.dart';
import 'package:card_sync_ai/exports.dart';
import 'package:card_sync_ai/managers/loading_manager.dart';
import 'package:card_sync_ai/models/schedule_model.dart';
import 'package:card_sync_ai/utils/select_option.dart';
import 'package:form_validator/form_validator.dart';
import 'package:intl/intl.dart';

import '../constants/field_const.dart';



class ScheduleActivityForm extends StatefulWidget {
  const ScheduleActivityForm({super.key});

  @override
  State<ScheduleActivityForm> createState() => _ScheduleActivityFormState();
}

class _ScheduleActivityFormState extends State<ScheduleActivityForm> {
  final _formKey = GlobalKey<FormState>();
  final TextEditingController _summaryController = TextEditingController();
  final TextEditingController _noteController = TextEditingController();
  DateTime? _dueDate; // Setting initial date as in screenshot

  // List<ActivityModel> _activities = [];
  // List<AssignModel> _assignList = [];

  ActivityModel? _selectedActivity;
  AssignModel? _selectedAssign;

  Future<List<ActivityModel>> _getAllActivities() async {
    //
    LoadingManager.startLoading();
    final result = await Get.find<BusinessCardService>().getActivitiesList();
    LoadingManager.dismissLoading();
    // _activities = result;
    if (mounted) setState(() {});
    return result;
    //
  }

  Future<List<AssignModel>> _getAllAssign() async {
    //
    LoadingManager.startLoading();
    final result = await Get.find<BusinessCardService>().getAssignList();
    LoadingManager.dismissLoading();
    // _assignList = result;
    if (mounted) setState(() {});
    //
    return result;
  }

  void _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;
    final formData = ScheduleFormModel(
      activityType: _selectedActivity?.name ?? "",
      dueDate: _dueDate ?? DateTime.now(),
      summary: _summaryController.text,
      assignedTo: _selectedAssign?.name ?? "",
      assignedToId: _selectedAssign!.id.toString(),
      note: _noteController.text,
    );
    Get.back(result: formData);
  }

  @override
  void initState() {
    _getAllActivities();
    _getAllAssign();
    super.initState();
  }

  @override
  void dispose() {
    _summaryController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Padding(
        padding: const EdgeInsets.all(10.0),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 15),
              InkWell(
                onTap: () async {
                  final result = await _getAllActivities();
                  final selectedOption = await selectOption<ActivityModel>(
                    options: result,
                    toText: (item) {
                      return (item as ActivityModel).name;
                    },
                  );
                  _selectedActivity = selectedOption;
                  if (mounted) setState(() {});
                },
                child: IgnorePointer(
                  child: TextFormField(
                    key: GlobalKey(),
                    initialValue: _selectedActivity?.name,
                    decoration: CommonStyle.inputDecoration(
                      labelText: "Activity Type",
                      showSelectableIcon: true,
                    ),
                    validator: ValidationBuilder().required().build(),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: () async {
                  final currentDate = DateTime.now();
                  final selectedDate = await showDatePicker(
                    context: context,
                    initialDate: _dueDate ?? currentDate,
                    firstDate: currentDate,
                    lastDate: DateTime(currentDate.year + 10),
                  );

                  if (selectedDate == null) {
                    return;
                  }

                  _dueDate = selectedDate;
                  if (mounted) setState(() {});
                },
                child: IgnorePointer(
                  key: GlobalKey(),
                  child: TextFormField(
                    decoration: CommonStyle.inputDecoration(
                      labelText: "Due Date",
                      showSelectableIcon: true,
                    ),
                    initialValue: _dueDate == null
                        ? null
                        : DateFormat.yMEd().format(_dueDate!),
                    validator: ValidationBuilder().required().build(),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _summaryController,
                decoration: CommonStyle.inputDecoration(
                  labelText: "Summary (e.g. Discuss proposal)",
                ),
                validator: ValidationBuilder().required().build(),
              ),
              const SizedBox(height: 16),
              InkWell(
                onTap: () async {
                  final result = await _getAllAssign();
                  final selectedOption = await selectOption<AssignModel>(
                    options: result,
                    toText: (item) {
                      return (item as AssignModel).name;
                    },
                  );
                  _selectedAssign = selectedOption;
                  if (mounted) setState(() {});
                },
                child: IgnorePointer(
                  child: TextFormField(
                    key: GlobalKey(),
                    decoration: CommonStyle.inputDecoration(
                      labelText: "Assigned to",
                      showSelectableIcon: true,
                    ),
                    initialValue: _selectedAssign?.name,
                    validator: ValidationBuilder().required().build(),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _noteController,
                decoration: CommonStyle.inputDecoration(
                  labelText: "Log a note",
                ),
                minLines: 4,
                maxLines: 6,
              ),
              SizedBox(height: 25),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).primaryColor,
                    foregroundColor: Colors.white,
                    minimumSize: Size(double.infinity, 50),
                  ),
                  onPressed: _handleSubmit,
                  child: Text("Schedule"),
                ),
              ),
              SizedBox(height: 15),
            ],
          ),
        ),
      ),
    );
  }
}
