import type { Like } from "./like.types";
import type { User } from "./user.types";
import type { Comment } from "./comment.types";

export interface UserSummary {
  id?: string;
  name: string;
  username: string;
  profileImg?: string | null;
}

export interface CreatePost {
  text: string | null;
  media?: File | null;
}

export interface UpdatePost {
  text: string | null;
  media?: File | null;
}

export interface GetPost {
  id: string;
}

export interface DeletePost {
  id: string;
}

export interface Post {
  id: string;
  text: string;
  imageUrl: string | null;
  mediaType?: "IMAGE" | "VIDEO" | null;
  likes: Like[];
  comments: Comment[];
  reposts?: Array<{
    id: string;
    user: User;
  }>;
  createdAt: string;
  updatedAt: string | null;
  user: User;
  repostedBy?: User | null;
  repostedAt?: string | null;
}

export interface FeedPostSummary {
  id: string;
  text: string | null;
  imageUrl: string | null;
  mediaType?: "IMAGE" | "VIDEO" | null;
  likesCount: number;
  commentsCount: number;
  likedByViewer: boolean;
  createdAt: string;
  updatedAt: string | null;
  user: UserSummary;
  repostedBy?: UserSummary | null;
  repostedAt?: string | null;
}

export type PostCard = Post | FeedPostSummary;
