import { useState } from "react";

interface AvatarProps {
  avatar: string;
  avatarColor: string;
  name: string;
  size?: "sm" | "md" | "lg";
  className?: string;
}

export const Avatar = ({
  avatar,
  avatarColor,
  name,
  size = "md",
  className = "",
}: AvatarProps) => {
  // Guarda a URL que falhou, assim uma nova URL volta a ser tentada
  const [failedAvatar, setFailedAvatar] = useState<string | null>(null);
  const imageFailed = failedAvatar === avatar;

  // Detecta se o avatar é uma URL de imagem
  const isImageUrl =
    avatar.startsWith("http") ||
    avatar.startsWith("data:") ||
    avatar.includes(".");

  // Define tamanhos
  const sizeClasses = {
    sm: "w-8 h-8 text-xs",
    md: "w-10 h-10 text-sm",
    lg: "w-12 h-12 text-base",
  };

  const sizeClass = sizeClasses[size];

  if (isImageUrl) {
    return (
      <div className={`${sizeClass} rounded-full overflow-hidden ${className}`}>
        {imageFailed ? (
          // Fallback para iniciais se a imagem falhar (renderizado pelo React,
          // sem innerHTML, para que o nome nunca seja interpretado como HTML)
          <div
            className={`${avatarColor} w-full h-full flex items-center justify-center font-medium`}
          >
            {name
              .split(" ")
              .map((n) => n[0] ?? "")
              .join("")
              .toUpperCase()}
          </div>
        ) : (
          <img
            src={avatar}
            alt={name}
            className="w-full h-full object-cover"
            onError={() => setFailedAvatar(avatar)}
          />
        )}
      </div>
    );
  }

  // Renderiza iniciais
  return (
    <div
      className={`${sizeClass} rounded-full ${avatarColor} flex items-center justify-center font-medium ${className}`}
    >
      <span>{avatar}</span>
    </div>
  );
};
