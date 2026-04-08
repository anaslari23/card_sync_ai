import 'package:card_sync_ai/configs/app_theme.dart';
import 'package:card_sync_ai/exports.dart';
import 'package:intl/intl.dart';
import 'package:timeago/timeago.dart' as timeago;

class BusinessCardTile extends StatefulWidget {
  final BusinessCardModel card;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const BusinessCardTile({
    super.key,
    required this.card,
    this.onTap,
    this.onDelete,
  });

  @override
  State<BusinessCardTile> createState() => _BusinessCardTileState();
}

class _BusinessCardTileState extends State<BusinessCardTile>
    with TickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.98).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );

    // Add pulse animation for pending sync status
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5, horizontal: 2),
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: GestureDetector(
          onTapDown: (_) => _controller.forward(),
          onTapUp: (_) {
            _controller.reverse();
            if (widget.onTap != null) widget.onTap!();
          },
          onTapCancel: () => _controller.reverse(),
          child: _buildCardContent(),
        ),
      ),
    );
  }

  Widget _buildCardContent() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.fromRGBO(
                AppTheme.primaryColor.red + 10,
                AppTheme.primaryColor.green + 10,
                AppTheme.primaryColor.blue + 10,
                1.0), // Slightly lighter variant
            AppTheme.primaryColor,
            AppTheme.primaryColor.withValues(alpha: 0.8),
            AppTheme.primaryColor.withValues(alpha: 0.4),
            AppTheme.cardColor.withValues(alpha: 0.6),
          ],
          stops: const [0.0, 0.25, 0.5, 0.75, 1.0],
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withOpacity(0.4),
            offset: const Offset(0, 3),
            blurRadius: 8,
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Colors.white.withOpacity(0.1),
            offset: const Offset(0, -1),
            blurRadius: 4,
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildCardHeader(),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildCompactName(),
                      const SizedBox(height: 5),
                      _buildCompactJobInfo(),
                      if (_hasContactInfo) _buildCompactContactInfo(context),
                    ],
                  ),
                ),
                if (widget.onDelete != null) _buildDeleteButton(),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardHeader() {
    final now = widget.card.createdAt;
    final date = DateFormat.yMMMEd().add_jm().format(now);
    final timeAgo = timeago.format(now, locale: 'en_short'); // 15m

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            const Icon(
              Icons.calendar_today_outlined,
              size: 12,
              color: Colors.white70,
            ),
            const SizedBox(width: 4),
            Text(
              date,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 3),
            Text(
              " ($timeAgo)",
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.white,
              ),
            ),
          ],
        ),
        _buildSyncStatusBadge(),
      ],
    );
  }

  Widget _buildSyncStatusBadge() {
    final isSynced = widget.card.savedToOdoo;

    // Define colors that blend better with the card's blue theme
    final backgroundColor = isSynced
        ? Colors.teal.withOpacity(0.25)
        : Colors.amber.withOpacity(0.25);
    final borderColor =
        isSynced ? Colors.teal.withOpacity(0.6) : Colors.amber.withOpacity(0.6);
    final glowColor =
        isSynced ? Colors.teal.withOpacity(0.2) : Colors.amber.withOpacity(0.2);

    final Widget badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: borderColor,
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: glowColor,
            blurRadius: 3.0,
            spreadRadius: 0.5,
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isSynced ? Icons.check_circle : Icons.sync,
            size: 10,
            color: Colors.white,
          ),
          const SizedBox(width: 3),
          Text(
            isSynced ? "SYNCED" : "PENDING",
            style: const TextStyle(
              fontSize: 9,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
              color: Colors.white,
            ),
          ),
          if (isSynced && widget.card.leadId != null) ...[
            const SizedBox(width: 2),
            Text(
              "#${widget.card.leadId}",
              style: TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.w500,
                color: Colors.white.withOpacity(0.9),
              ),
            ),
          ],
        ],
      ),
    );

    // Apply pulsating animation only to pending sync status
    if (!isSynced) {
      return AnimatedBuilder(
        animation: _pulseAnimation,
        builder: (context, child) {
          return Transform.scale(
            scale:
                Tween<double>(begin: 0.92, end: 1.0).evaluate(_pulseAnimation),
            child: badge,
          );
        },
      );
    }

    return badge;
  }

  Widget _buildCompactName() {
    return Text(
      widget.card.fullName ?? 'Unknown Contact',
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w600,
        color: Colors.white,
        letterSpacing: 0.2,
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );
  }

  Widget _buildCompactJobInfo() {
    return Row(
      children: [
        if (widget.card.position != null) ...[
          Text(
            widget.card.position!,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Colors.white,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
        if (widget.card.position != null &&
            widget.card.companyName != null) ...[
          const Text(
            " • ",
            style: TextStyle(
              fontSize: 12,
              color: Colors.white70,
            ),
          ),
        ],
        if (widget.card.companyName != null) ...[
          Flexible(
            child: Text(
              widget.card.companyName!,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w400,
                color: Colors.white70,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildCompactContactInfo(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        children: [
          if (widget.card.primaryPhone != null)
            _buildCompactInfoItem(
                Icons.phone_outlined, widget.card.primaryPhone!),
          if (widget.card.email != null)
            _buildCompactInfoItem(Icons.email_outlined, widget.card.email!),
          if (widget.card.website != null)
            _buildCompactInfoItem(
                Icons.language_outlined, widget.card.website!),
        ],
      ),
    );
  }

  Widget _buildCompactInfoItem(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            size: 10,
            color: Colors.white,
          ),
          const SizedBox(width: 3),
          Flexible(
            child: Text(
              text,
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w400,
                color: Colors.white,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDeleteButton() {
    return InkWell(
      onTap: widget.onDelete,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.2),
          borderRadius: BorderRadius.circular(6),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          size: 16,
          color: Colors.white,
        ),
      ),
    );
  }

  bool get _hasContactInfo =>
      widget.card.primaryPhone != null ||
      widget.card.email != null ||
      widget.card.website != null;
}
