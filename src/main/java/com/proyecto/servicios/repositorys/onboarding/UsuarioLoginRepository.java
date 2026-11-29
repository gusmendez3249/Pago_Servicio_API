package com.proyecto.servicios.repositorys.onboarding;

import com.proyecto.servicios.entity.onboarding.UsuarioLoginEntity;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

@Repository
public interface UsuarioLoginRepository extends JpaRepository<UsuarioLoginEntity, Long> {

    Optional<UsuarioLoginEntity> findByUsername(String username);

    Optional<UsuarioLoginEntity> findByTokenHash(String tokenHash);



    boolean existsByUsername(String username);

    Optional<UsuarioLoginEntity> findByClienteId(Long clienteId);

    List<UsuarioLoginEntity> findByIsLoggedInTrue();

    /**
     * Suma un intento fallido en una sola sentencia UPDATE (atómica ante peticiones concurrentes)
     * y bloquea la cuenta hasta {@code hasta} al alcanzar {@code maxIntentos}.
     */
    @Modifying(flushAutomatically = true, clearAutomatically = true)
    @Query("UPDATE UsuarioLoginEntity u SET u.intentosFallidos = u.intentosFallidos + 1, " +
            "u.bloqueadoHasta = CASE WHEN u.intentosFallidos + 1 >= :maxIntentos THEN :hasta ELSE u.bloqueadoHasta END " +
            "WHERE u.id = :id")
    int registrarIntentoFallido(@Param("id") Long id, @Param("maxIntentos") short maxIntentos, @Param("hasta") LocalDateTime hasta);

    /** Bloquea la fila del usuario: serializa las recargas de un mismo ejecutivo para que el tope diario no se rebase. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select u from UsuarioLoginEntity u where u.id = :id")
    Optional<UsuarioLoginEntity> findByIdParaActualizar(@Param("id") Long id);

    /** Bloquea la fila del usuario dueño del desafío: dos verificaciones simultáneas no pueden usar el mismo código. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select u from UsuarioLoginEntity u left join fetch u.cliente where u.desafioHash = :hash")
    Optional<UsuarioLoginEntity> findByDesafioHashParaActualizar(@Param("hash") String hash);
}
