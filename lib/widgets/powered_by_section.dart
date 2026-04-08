import '../constants/asset_constant.dart';
import '../exports.dart';

class PoweredBySection extends StatelessWidget {
  const PoweredBySection({
    super.key,
    required this.context,
  });

  final BuildContext context;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.only(bottom: 8.0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                'Powered by',
                style: TextStyle(
                  color: Theme.of(context).primaryColor,
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 4),
              Image.asset(
                AssetConstant.piLogo,
                // height: 20,
                width: 120,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
