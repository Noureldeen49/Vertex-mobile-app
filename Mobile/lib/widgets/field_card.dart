import 'package:material_ui/material_ui.dart';

import '../models/vertex_models.dart';
import '../services/vertex_repository.dart';
import '../theme/vertex_theme.dart';
import '../utils/egypt_time.dart';
import 'common.dart';

double? averageRating(List<Rating> ratings) => ratings.isEmpty
    ? null
    : ratings.fold<int>(0, (total, rating) => total + rating.stars) /
          ratings.length;

int fieldRatingCount(SportsField field, List<Rating> ratings) =>
    field.storedRatingCount ?? ratings.length;

double? fieldAverage(SportsField field, List<Rating> ratings) {
  final count = field.storedRatingCount;
  if (count == null) return averageRating(ratings);
  return count == 0 ? null : field.storedRatingSum! / count;
}

class FieldCard extends StatelessWidget {
  const FieldCard({
    super.key,
    required this.repo,
    required this.field,
    required this.onOpen,
  });
  final VertexRepository repo;
  final SportsField field;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final venue = repo.facility(field.facilityId);
    final stars = fieldAverage(field, repo.ratings(field.id));
    final saved = repo.isFavorite(field.id);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  VenueImage(
                    photo: field.photos.firstOrNull,
                    sport: field.sport,
                    fit: BoxFit.contain,
                    backgroundColor: deepGreen,
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Tag(
                      field.sport.label,
                      color: context.vxSurface.withValues(alpha: 0.94),
                      foreground: context.vxInk,
                      icon: sportIcon(field.sport),
                    ),
                  ),
                  Positioned(
                    top: 7,
                    right: 7,
                    child: IconButton(
                      tooltip: saved
                          ? 'Remove ${field.name} from saved'
                          : 'Save ${field.name}',
                      style: IconButton.styleFrom(
                        backgroundColor: context.vxSurface.withValues(
                          alpha: 0.94,
                        ),
                        foregroundColor: saved
                            ? context.vxAccent
                            : context.vxInk,
                      ),
                      onPressed: () => runAction(
                        context,
                        () => repo.toggleFavorite(field.id),
                      ),
                      icon: Icon(
                        saved ? Icons.favorite : Icons.favorite_border,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 11, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          field.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      if (stars != null) ...[
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.star_rounded,
                          size: 17,
                          color: brandGreen,
                        ),
                        Text(stars.toStringAsFixed(1)),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(Icons.place_outlined, color: context.vxMuted, size: 15),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          venue.location,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: context.vxMuted, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 17),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          field.type,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: context.vxMuted, fontSize: 12),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          field.price == null
                              ? 'Price pending'
                              : '${money(field.price!)} / slot',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
