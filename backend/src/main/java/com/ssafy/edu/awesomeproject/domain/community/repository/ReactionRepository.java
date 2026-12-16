package com.ssafy.edu.awesomeproject.domain.community.repository;

import com.ssafy.edu.awesomeproject.domain.community.entity.Reaction;
import com.ssafy.edu.awesomeproject.domain.community.entity.ReactionTargetType;
import com.ssafy.edu.awesomeproject.domain.community.entity.ReactionType;
import java.util.Optional;
import java.util.Collection;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface ReactionRepository extends JpaRepository<Reaction, Long> {
    Optional<Reaction> findByUser_IdAndTargetTypeAndTargetIdAndReactionType(
            Long userId, ReactionTargetType targetType, Long targetId, ReactionType reactionType);

    long countByTargetTypeAndTargetIdAndReactionType(
            ReactionTargetType targetType, Long targetId, ReactionType reactionType);

    interface TargetCount {
        Long getTargetId();
        Long getTotal();
    }

    @Query("""
            select r.targetId as targetId, count(r.id) as total from Reaction r
            where r.targetType = :type and r.reactionType = :reaction and r.targetId in :ids
            group by r.targetId
            """)
    List<TargetCount> countByTargets(
            @Param("type") ReactionTargetType type,
            @Param("reaction") ReactionType reaction,
            @Param("ids") Collection<Long> ids);
}
